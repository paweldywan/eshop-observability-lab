# eShop Web and Chat investigation

## Scope and evidence limits

- This is a small lab sample, not a production reliability estimate.
- The investigation notes do not identify the environment, source commit, investigator, or timezone for the displayed timestamps. Do not infer them.
- HTTP success does not prove that a chat answer completed.
- Unknown means evidence may be missing, stale, sampled, or invalid.
- Do not include customer content, credentials, or access tokens in incident notes.

## Observed facts

The supplied sample reports these chat outcomes:

| AppRoleName | Operations | Completed | Failed | Cancelled | InvalidEvidence | Latest (displayed) | EvidenceState |
|---|---:|---:|---:|---:|---:|---|---|
| chat-eshop-33nv4al4fnome | 4 | 1 | 3 | 0 | 0 | 1/1/2027, 12:57:41.068 PM | failures observed |
| web-eshop-33nv4al4fnome | 4 | 1 | 3 | 0 | 0 | 1/1/2027, 12:57:40.569 PM | failures observed |

HTTP request and latency measurements are separate from answer outcomes:

| AppRoleName | Requests | ServerErrors | HttpServerErrorPercent | P95Ms | Latest (displayed) |
|---|---:|---:|---:|---:|---|
| web-eshop-33nv4al4fnome | 21 | 3 | 14.285714285714286 | 1202.4899 | 1/1/2027, 12:59:59.879 PM |
| chat-eshop-33nv4al4fnome | 4 | 3 | 75 | 1600.3899 | 1/1/2027, 12:57:40.643 PM |

These are observations from the supplied sample only. `InvalidEvidence = 0` means no returned row was flagged by the query's validity checks; it does not prove all attempted operations were captured.

## Facts versus hypotheses

**Facts:** The sample contains three failed chat outcomes out of four for each role. It also contains HTTP 5xx responses and the P95 values shown above. The evidence state is `failures observed` for both roles.

**Not established:** The sample does not identify a root cause or prove that the Web and Chat failures share one cause. Configuration drift, a model deployment issue, or a Foundry dependency failure are hypotheses to investigate using correlated operation/dependency evidence and the Foundry response code. Do not treat any of these as a confirmed cause or change permissions based only on these counts.

## Verification

1. In Log Analytics, set the placeholders in [chat-outcomes.kql](../observability/chat-outcomes.kql), [evidence-health.kql](../observability/evidence-health.kql), [requests.kql](../observability/requests.kql), and [trace.kql](../observability/trace.kql) to the intended environment, source commit, and service roles. Confirm the time range and role attribution before interpreting results.
2. Use chat outcomes and correlated trace/dependency records to determine whether an answer completed. Check that the outcome is `completed`, evidence has `ItemCount == 1`, and the environment, source commit, and release ID match the investigated deployment.
3. Use request counts, 5xx percentage, and P95 as HTTP/service indicators only; do not use them as a substitute for answer outcomes.
4. [evidence-health.kql](../observability/evidence-health.kql) labels absent operations, a missing or older-than-five-minutes latest record, or invalid evidence as `unknown`. Otherwise, failed outcomes produce `failures observed`; no completed answers produces `unknown` only when there are also no failed outcomes. A zero-row/no-data result is not evidence of health. Missing, delayed, stale, sampled, incorrectly attributed, or invalid telemetry can all prevent a conclusion.

## Recovery and rollback

Before recovery, preserve the current deployment details and identify the previously validated artifact and its matching `manifest.json` source version. Confirm that ChatApi is hosted in App Service: the following redeploys the previous ChatApi artifact without rolling back infrastructure, Foundry, or the Web package. It does not apply to the course's Container Apps deployment (`infra/chat-container.bicep`), which uses a container image rather than `ChatApi.zip`; for that deployment, stop and escalate unless a validated container-image rollback procedure is available.

```powershell
$env:SOURCE_VERSION = "<previous-known-good-source-commit>"
pwsh .\scripts\Deploy-AppServiceRelease.ps1 `
  -Phase Chat `
  -ArtifactRoot "<previous-known-good-artifact-root>" `
  -MetadataRoot "<existing-release-metadata-root>"
```

Run this only with `AZURE_RESOURCE_GROUP` and `CHAT_API_CLIENT_ID` set for the intended lab, a `SOURCE_VERSION` matching the artifact manifest, and an existing `foundation.json` in the metadata root. The artifact root must contain the validated `ChatApi.zip` and the release test script. If those prerequisites or a known-good artifact are unavailable, stop and escalate rather than guessing values or deploying an unverified build.

`SOURCE_VERSION` validates the artifact; it does not update ChatApi's telemetry attribution. After restoring the Chat package and before collecting recovery evidence, set the target Chat App Service's `Observability__SourceVersion` app setting to the restored manifest's source version and confirm the restarted app uses it. Preserve Web's actual deployed source version; do not replace the shared foundation's observability version with the older Chat commit. For the checks below, run the queries separately for each role using that role's actual deployed commit as `SourceVersion`, and require both `source.commit` and `release.id` to match that commit.

After redeploying:

1. Confirm the release script's health, anonymous-access, and deployment checks succeed.
2. Run a fresh end-to-end catalog question and verify a complete, catalog-grounded answer. Correlate its operation and dependency evidence; require `chat.outcome = completed`, `ItemCount == 1`, and matching environment/source/release identifiers.
3. Rerun the outcome, evidence-health, and request queries separately for both roles using their actual deployed source versions. Replace each query's rolling time filter with an explicit UTC interval beginning after Chat's telemetry-setting restart and ending at the verification time; preserve earlier records separately as incident evidence. Confirm new, correctly attributed evidence is present, the outcome state is not `unknown`, and failed outcomes and HTTP 5xx rates are no longer increasing. Continue to treat HTTP success alone as insufficient.
4. If checks fail or telemetry remains unknown, stop repeated retries and escalate with the operation ID, time range, and relevant failure/Foundry response evidence. Alert resolution alone is not proof of healthy chat.

## Alert ownership

- **Proposed operational owner:** eShop application on-call rotation.
- **Named contact and notification channel:** Not provided in the supplied investigation notes; confirm and record them before relying on alert notifications.
- Do not assume an alert has a notification route merely because the rule exists.

## Follow-up

- GitHub issue: [paweldywan/eshop-observability-lab#7](https://github.com/paweldywan/eshop-observability-lab/issues/7)
