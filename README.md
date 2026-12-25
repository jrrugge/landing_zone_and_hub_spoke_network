# Landing zone and hub-and-spoke network on AWS (Terraform + GitHub Actions)

A multi-account AWS network, built in Terraform and deployed by a security-gated GitHub Actions pipeline.
Prod and Dev reach the internet through one central hub, and can never reach each other.

> **Reviewing this repo?** Start with [Reviewer's guide](#reviewers-guide-15-minutes). It walks you
> through the project in the order that makes it easiest to follow.

---

## Cost

Layers 1-3 cost almost nothing. The network (layers 4-6) is billed **by the hour while it exists**,
so deploy, test and destroy in one sitting. Approximate London prices; check the
[AWS Pricing Calculator](https://calculator.aws/) for current rates.

| | Per hour | Per month, left running |
| --- | --- | --- |
| 3 Transit Gateway attachments, NAT gateway, public IP, 2 t3.micro | ~$0.25-0.30 | ~$190, plus data |
| **This lab:** one 2-hour deploy, test and destroy | ~$0.50-1.00 total | |

**Production would cost more:** a NAT gateway per Availability Zone (~$37 a month each), ~$45 a
month per extra spoke, and the backlog items (Flow Logs, KMS keys, CloudWatch).

**Keep it in check:** set an AWS Budget alert, and destroy when you're done. A deploy left waiting
for approval builds nothing and costs nothing.

---

## Reviewer's guide (15 minutes)

Read these in order. Each step says what to look at and what it proves.

| # | Look at | What you'll see | Why it matters |
| --- | --- | --- | --- |
| 1 | [Architecture](#architecture) below | Four accounts, one hub, two spokes | The big picture before the code |
| 2 | [Repository layout](#repository-layout) | Six numbered layers and one module | Numbers are the build order |
| 3 | [`4-network/main.tf`](4-network/main.tf) | Hub VPC, NAT gateway, Transit Gateway, RAM share | The core of the network |
| 4 | [`modules/spoke/main.tf`](modules/spoke/main.tf) | One reusable spoke, used by Prod and Dev | A new environment is ~30 lines |
| 5 | [`6-tgw-routing/main.tf`](6-tgw-routing/main.tf) | Route table wiring and the blackhole route | How Prod and Dev are kept apart |
| 6 | [`.github/workflows/pr-checks.yml`](.github/workflows/pr-checks.yml) | Gitleaks, Trivy, fmt/validate/TFLint, read-only plan | What every change must pass |
| 7 | [`.github/workflows/deploy_network.yml`](.github/workflows/deploy_network.yml) | Plan, manual approval, then apply layer by layer | How changes reach AWS |
| 8 | [`1-bootstrap/github-oidc.tf`](1-bootstrap/github-oidc.tf) | OIDC trust, read-only plan role, gated apply role | No AWS keys in GitHub |
| 9 | [`.trivyignore`](.trivyignore) | Accepted security findings, each with a reason | Risk decisions are reviewed in code |
| 10 | **Pull request #1** → Checks tab | Every check passing, including code scanning | Evidence the gates work |
| 11 | **Security and quality** tab → Code scanning | Fixed, accepted and open findings | The security backlog, in the open |
| 12 | **Actions** tab | Plan → approval → apply runs | Evidence of approval-gated deploys |

---

## Architecture

![Architecture diagram](images/architecture.png)

| Piece | Account | What it does |
| --- | --- | --- |
| AWS Organizations, SCPs, CloudTrail | Management | Accounts, guardrails, one audit trail for every account |
| IAM Identity Center | Management | Single sign-on, different access per group and account |
| Hub VPC `10.0.0.0/16` | Network | NAT gateway (the only way out) and Transit Gateway subnets |
| Transit Gateway + RAM share | Network | Connects hub, Prod and Dev; shared with the Workloads OU |
| Prod VPC `10.4.0.0/16`, Dev VPC `10.8.0.0/16` | Prod, Dev | Private subnets only, attached to the Transit Gateway |

**Routing in one line:** spokes send everything to the Transit Gateway; internet traffic goes out
through the hub's NAT gateway; a `10.0.0.0/8` blackhole route drops spoke-to-spoke traffic.

Three accounts attached to one Transit Gateway, seen from the Network account:

![Transit Gateway attachments: hub, Prod and Dev, all Available](images/tgw-attachments.png)

The spoke route table: internet traffic to the hub, internal traffic dropped:

![spoke-rt: 0.0.0.0/0 to the hub, 10.0.0.0/8 blackhole](images/spoke-rt-routes.png)

The hub route table learns both spoke ranges automatically, so replies find their way back:

![hub-rt: 10.4.0.0/16 and 10.8.0.0/16 propagated](images/hub-rt-routes.png)

---

## Repository layout

```
1-bootstrap/          state bucket, GitHub OIDC roles          (management, run by hand)
2-organization/       organization, OUs, accounts, SCPs, CloudTrail (management, run by hand)
3-iam/                Identity Center groups and permission sets   (management, run by hand)
4-network/            hub VPC, NAT, Transit Gateway, RAM share     (Network, pipeline)
5-environments/dev/   Dev spoke, calls modules/spoke               (Dev, pipeline)
5-environments/prod/  Prod spoke, calls modules/spoke              (Prod, pipeline)
6-tgw-routing/        connects the spokes to the TGW route tables  (Network, pipeline)
modules/spoke/        one reusable spoke
.github/workflows/    pr-checks, deploy_network, destroy, tf-security-scan
.trivyignore          accepted security findings, with reasons
```

Each layer has its own state file in S3. Layers pass values forward with outputs and
`terraform_remote_state`. Layers 1-3 change rarely and affect everything, so they stay manual.

---

## The pipeline

| When | Workflow | What happens |
| --- | --- | --- |
| Every pull request | `pr-checks.yml` | Gitleaks, Trivy, `fmt`/`validate`/TFLint on every layer, read-only plan of layers 4-6 |
| Merge to `main` | `deploy_network.yml` | Plan, **wait for approval**, then plan and apply each layer: 4 → dev → prod → 6 |
| On demand | `destroy.yml` | Type `destroy`, **wait for approval**, then 6 → prod → dev → 4 |
| Merge, weekly, on demand | `tf-security-scan.yml` | Trivy scans `main`, so existing code is re-checked against new rules |

Every check passing on a pull request, including Trivy's code scanning gate:

![PR checks passing: Gitleaks, Trivy, lint, Plan and code scanning](images/pr-checks-passing.png)

The pipeline catching a real mistake on its first run (an unused variable), with the plan skipped:

![First run: TFLint fails, Plan skipped](images/pr-checks-tflint-catch.png)

After a merge, the deploy plans with the read-only role, then waits for a reviewer to approve `production`. Nothing is built until then:

![Deploy network: Plan passed, Apply waiting for review](images/deploy-waiting-approval.png)

The approval is recorded with a comment in the run's history:

![Review pending deployments: production approved with a comment](images/review-deployment-approval.png)

After approval, the pipeline builds the whole network across three accounts in about 7 minutes:

![Deploy network: Plan and Apply both passed](images/deploy-success.png)

### Security controls and where to find them

| Control | Where |
| --- | --- |
| No stored AWS keys (OIDC, short-lived credentials) | `1-bootstrap/github-oidc.tf` |
| Plans can only read, in every account | `TerraformPlanRole` in `github-oidc.tf`; `member_role_name` in layers 4-6 |
| Apply role usable only from the approved `production` environment | Trust policy in `github-oidc.tf` |
| Manual approval for every apply and destroy | GitHub → Settings → Environments → `production` |
| Protected `main`: PR required, all checks must pass | GitHub → Settings → Rules → `protect-main` |
| One deploy or destroy at a time | `concurrency` in `deploy_network.yml` and `destroy.yml` |
| Actions pinned to exact commits | Every `uses:` line in `.github/workflows/` |
| Secrets scanning | Gitleaks job in `pr-checks.yml` |
| Infrastructure misconfiguration scanning | Trivy in `pr-checks.yml` and `tf-security-scan.yml` |
| Workflow file scanning | CodeQL default setup (GitHub settings) |

The apply role trusts only jobs from this repo running in the approved `production` environment (line 13):

![Apply role trust policy, limited to environment:production](images/apply-role-trust-policy.png)

Every apply and destroy waits for a named reviewer; admins can't bypass it, and only `main` can deploy:

![production environment: required reviewer, admin bypass off, main only](images/production-approval-gate.png)

Nothing merges into `main` unless every check passes, and no open High or Critical Trivy finding remains:

![Ruleset: required status checks](images/ruleset-required-checks.png)

![Ruleset: Trivy code scanning required, High or higher blocks](images/ruleset-required-trivy.png)

---

## Security findings: fixed and accepted

The first scan flagged 13 High and Critical findings (each spoke finding appears twice: Prod and Dev share one module):

![Trivy: 13 open findings before hardening](images/trivy-findings-before.png)

**Fixed in code** (one commit per fix, named after the Trivy rule):

- AWS-0028: IMDSv2 required on instances
- AWS-0131: instance disks encrypted
- AWS-0086/0087/0091/0093: public access blocked on the CloudTrail log bucket

**Accepted** (recorded in [`.trivyignore`](.trivyignore)):

| Rule | Why accepted | Production would |
| --- | --- | --- |
| AWS-0104 egress to any IP | Traffic is forced through the hub NAT; HTTPS out is needed for Session Manager | Restrict to HTTPS or use VPC endpoints and an egress firewall |
| AWS-0132 S3 KMS key | Already AES-256 (SSE-S3); KMS adds cost and key-policy management | Use a KMS key per data class |
| AWS-0015 CloudTrail KMS key | AES-256, and an SCP stops CloudTrail being switched off | Use a dedicated audit-log key in a security account |

**Open on purpose (Medium/Low):** VPC Flow Logs, CloudTrail bucket versioning and access logging,
CloudTrail to CloudWatch. They don't block merges and form the production backlog.

---

## Run it yourself

**Prerequisites:** Terraform 1.12+, AWS CLI signed in to the management account, an AWS organization
with Network, Prod and Dev accounts.

**One-off setup (by hand):**

```bash
terraform -chdir=1-bootstrap init && terraform -chdir=1-bootstrap apply
terraform -chdir=2-organization init && terraform -chdir=2-organization apply
terraform -chdir=3-iam init && terraform -chdir=3-iam apply
```

Before applying `1-bootstrap`, set `github_repo_claim` to `<owner>@<owner-id>/<repo>@<repo-id>`,
using the IDs from `https://api.github.com/repos/<owner>/<repo>`. GitHub's OIDC token names the repo
by these IDs, and AWS rejects any token that doesn't match.

**Network:** merge to `main` and approve the deploy, or run by hand in order:

```bash
for layer in 4-network 5-environments/dev 5-environments/prod 6-tgw-routing; do
  terraform -chdir="$layer" init && terraform -chdir="$layer" apply
done
```

**Prove it works** (Session Manager on each test instance):

| Test | On | Command | Expect |
| --- | --- | --- | --- |
| Prod reaches the internet | `prod-app-a` | `curl -I https://www.google.com` | `HTTP/2 200` |
| Dev reaches the internet | `dev-app-a` | `curl -I https://www.google.com` | `HTTP/2 200` |
| Prod can't reach Dev | `prod-app-a` | `ping -c 4 <dev IP>` | `100% packet loss` |

![Prod reaches the internet: HTTP/2 200](images/test-prod-internet.png)

![Dev reaches the internet: HTTP/2 200](images/test-dev-internet.png)

![Prod to Dev blocked: 100% packet loss](images/test-prod-to-dev-blocked.png)

Dev's security group allows ping from `10.0.0.0/8`, so the failed ping proves the Transit Gateway
blackhole is what keeps the environments apart.

**Tear down** (NAT gateway and attachments cost money by the hour): run the **Destroy network**
workflow, or destroy by hand in reverse: 6 → prod → dev → 4. Leave layers 1-3 in place.

Destroy is guarded twice: type `destroy` to start it, then approve `production`:

![Destroy network: type destroy to confirm](images/destroy-confirm.png)
