# How I tested the deployment

[Back to the architecture](../README.md#architecture)

I ran the live tests before replacing the file-renaming workflow with the `enable_runtime` variable. I then checked the new switch with two Terraform plans against the existing foundation.

## Load balancing and replacement

I sent ten separate requests to the ALB. The HTTP response included the private hostname of the server that answered. One server answered six requests and the other answered four. This showed that both servers served requests through the public endpoint. A sample of ten requests does not establish a long-term routing ratio.

I then terminated one instance in the lab and continued sending requests. The surviving hostname appeared repeatedly. Two requests hit the five-second client timeout. A new hostname appeared alongside the survivor, showing that the replacement was serving traffic. The service remained reachable for many requests, but clients experienced a brief disruption. The client logs alone do not establish why those two requests timed out.

### Repeat the read-only HTTP check

With the runtime already deployed, run the following in the project directory. The output contains internal hostnames. Redact identifiers before sharing logs.

```bash
alb_dns=$(terraform output -raw alb_dns_name) && {
  for attempt in {1..10}
  do
    date -u '+%H:%M:%S UTC'
    curl --fail --silent --show-error --max-time 5 "http://${alb_dns}/"
    printf '\n'
    sleep 2
  done
}
```

Look for different values in the `Served by` line. Compare them with the private DNS names of the registered instances. The target group's health status tells you which servers passed the probe. The returned hostnames show which servers answered your requests.

## CPU scaling

I used a timed Bash workload to generate CPU load on the initial servers. CloudWatch showed average CPU utilization near 80%, above the 60% target. The Auto Scaling activity history identified the scaling policy as the reason capacity changed.

| Time on December 22, 2026 (UTC) | Observation |
| --- | --- |
| 20:59:14 | The group requested two instances at creation. |
| 21:08:12 | The high CPU alarm triggered the policy. Desired capacity increased from 2 to 3. |
| 21:08:18 | Auto Scaling started the third instance. I subsequently verified that the target group showed three healthy targets. |
| 21:30:59 | The low CPU alarm triggered the policy. Desired capacity fell from 3 to 2. |
| 21:31:04 | Auto Scaling selected one instance for termination and began draining connections. |

```mermaid
sequenceDiagram
    participant CW as CloudWatch
    participant ASG as EC2 Auto Scaling
    participant ALB as Load balancer
    participant EC2 as Third instance
    CW->>ASG: High CPU alarm
    ASG->>EC2: Increase desired capacity from 2 to 3 and launch
    ASG->>ALB: Register target
    ALB->>EC2: GET /health on port 8080
    EC2-->>ALB: HTTP 200
    Note over ALB,EC2: The target group shows three healthy targets
    CW->>ASG: Low CPU alarm after the load subsides
    Note over ASG,ALB: Desired capacity returns to 2 and one target drains
```

The test verified automatic scaling in response to CPU utilization. It did not measure requests per second or latency under real customer traffic. The last recorded scale-in event showed draining in progress, so I report the capacity decision separately from termination completion.

### Inspect a live run

These commands read the Auto Scaling history and target status. Substitute your profile name if it differs. The AWS CLI can show resource identifiers, so review its output locally.

```bash
aws autoscaling describe-scaling-activities \
  --auto-scaling-group-name project-1-app-asg \
  --profile cloud-lab --region us-east-1 \
  --query 'Activities[].[StartTime,StatusCode,Cause]' --output table
```

```bash
target_group=$(aws elbv2 describe-target-groups \
  --names project-1-app-tg --profile cloud-lab --region us-east-1 \
  --query 'TargetGroups[0].TargetGroupArn' --output text) &&
aws elbv2 describe-target-health \
  --target-group-arn "$target_group" --profile cloud-lab --region us-east-1 \
  --query 'TargetHealthDescriptions[].[Target.Id,Target.Port,TargetHealth.State,TargetHealth.Reason]' \
  --output table
```

## Email notifications

I confirmed the SNS subscription and received a direct test email. A short dip to one healthy target lasted for only one observed data point. The alarm required two consecutive low readings. I separately simulated an ALARM transition and received the email. The initial OK notification came from an INSUFFICIENT_DATA to OK transition.

This verifies the notification path. A remaining test is to observe an actual sustained breach followed by recovery and compare both notifications with the metric history.

## Terraform runtime control

| Input | Observed result against the existing foundation |
| --- | --- |
| Default `enable_runtime=false` | No changes. |
| `-var="enable_runtime=true"` | 6 to add, 0 to change, 0 to destroy. The ALB DNS output was pending creation. |

Both checks used `terraform plan`. No resources were deployed during this refactor check.
