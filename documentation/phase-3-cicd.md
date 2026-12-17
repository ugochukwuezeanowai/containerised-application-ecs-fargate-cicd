# Phase 3: Automated deployments with GitHub Actions

**Result:** A push to `main` that changes the app deploys both services to ECS in a median of 3 min 57 s, with new code serving live traffic about 2 minutes after the commit, 0 failed requests during the rollout, and 0 AWS credentials stored in GitHub.

## How the pipeline works

1. A push to `main` that changes `app/**` (or the workflow file) starts the workflow. It can also be started by hand.
2. GitHub gives the runner a signed identity token (OIDC). The runner exchanges it with AWS STS for temporary credentials for one IAM role. No access keys exist anywhere.
3. For each service (product and cart, in parallel): build the Docker image, tag it with the commit ID, push it to ECR.
4. Read the service's current task definition, replace only the image, register it as a new revision.
5. Update the ECS service to the new revision and wait until it is stable (new tasks healthy, old tasks drained).

Because every image is tagged with its commit ID, earlier versions stay in ECR. The rolling deployment keeps the old tasks serving until the new ones pass health checks.

## Security design

- The IAM role trusts GitHub only for this repository and only for the `main` branch. A fork, another repository or another branch cannot assume it.
- Permissions are limited to: log in to ECR and push to the two repositories; register task definitions; update and describe the two services; pass the two task roles to ECS.
- The only value stored in GitHub is the role ARN, kept as an encrypted secret so the account ID stays private. It is a name, not a credential.

Trust policy (account ID replaced):

```json
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": { "Federated": "arn:aws:iam::<ACCOUNT_ID>:oidc-provider/token.actions.githubusercontent.com" },
    "Action": "sts:AssumeRoleWithWebIdentity",
    "Condition": {
      "StringEquals": { "token.actions.githubusercontent.com:aud": "sts.amazonaws.com" },
      "StringLike": { "token.actions.githubusercontent.com:sub": [
        "repo:<OWNER>/containerised-application-ecs-fargate-cicd:ref:refs/heads/main",
        "repo:<OWNER>@*/containerised-application-ecs-fargate-cicd@*:ref:refs/heads/main"
      ]}
    }
  }]
}
```

## Measured results

| Measurement | Result | How it was measured |
|---|---|---|
| Pipeline run time (median of 4 clean runs) | 3 min 57 s (runs: 3m 43s, 3m 56s, 3m 57s, 4m 01s) | "Total duration" on each GitHub Actions run |
| Push-to-live | new version first answered live about 2 minutes after the commit; the run then finished at 3 min 56 s once old tasks drained | A watcher polled `/product/health` once per second through the load balancer; the response gained `"version":"2"` after the commit |
| Failed requests during the rollout | 0 (every poll returned HTTP 200) | same watcher |
| Stored AWS credentials | 0 | OIDC temporary credentials only |

Commit time was recorded to the minute, so the push-to-live figure is "about 2 minutes".

## The one real problem: the first runs were rejected by AWS

The first two runs failed at the credentials step with "Not authorized to perform sts:AssumeRoleWithWebIdentity", even though the trust policy looked right. A temporary debug step printed the identity GitHub actually sends. It now includes permanent numeric IDs for the owner and the repository (`owner@123/repo@456`), which the standard trust condition does not match. Allowing the numeric IDs with wildcards, while still pinning the owner name, repository name and branch, fixed it. The debug step was then removed.

## Screenshots

![GitHub Actions run: both services deployed, 3m 56s](../screenshots/phase-3-cicd/04-pipeline-run-6-green.png)

![The only repository secret is the role ARN](../screenshots/phase-3-cicd/03-github-secret.png)

![The deploy role GitHub Actions assumes](../screenshots/phase-3-cicd/02-deploy-role.png)

![Health check once per second during a rollout: every response 200, then version 2](../screenshots/phase-3-cicd/06-live-switch-all-200.png)

## What this phase does not cover

Automatic rollback on a failed deployment (a failed run leaves the old tasks serving, but rollback was not tested), pull request previews, automated tests before deploy, and image vulnerability gates.
