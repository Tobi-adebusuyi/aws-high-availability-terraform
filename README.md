# Multi-AZ web service on AWS with Terraform

I deployed a web service on private EC2 instances across two Availability Zones. I tested recovery and CPU scaling separately.

- **Instance recovery.** I terminated one of two instances and kept sending requests through the load balancer. The other instance kept responding. Two requests timed out before the replacement’s hostname appeared in the responses.
- **Scale-out from 2 to 3.** A timed workload drove average CPU to about 80%, above the 60% target. EC2 Auto Scaling launched a third instance. All three targets passed load balancer health checks.
- **Scale-in.** When CPU usage fell, Auto Scaling reduced desired capacity from 3 to 2 and one target began draining connections.

[View the test timeline and verification commands](docs/validation.md)

## Architecture

![An internet-facing load balancer spans two public subnets in us-east-1. It forwards HTTP traffic from port 80 to private EC2 targets on port 8080 across two Availability Zones.](docs/architecture.svg)

The browser resolves the load balancer's DNS name. The Application Load Balancer (ALB) accepts HTTP on port 80. Its listener forwards requests to a target group, and the ALB connects to a selected instance on its private address. The application returns its hostname so repeated requests reveal which server answered.

| Connection | Security group rule |
| --- | --- |
| Internet to ALB | Allow inbound TCP 80 from `0.0.0.0/0`. |
| ALB to application | Allow outbound TCP 8080 to the application security group. |
| Application from ALB | Allow inbound TCP 8080 from the ALB security group. |

The public subnets route internet traffic through an internet gateway. The private subnets use local VPC routing, with no direct internet route or NAT gateway. The launch template uses Amazon Linux 2023, requires IMDSv2 and runs the startup script from `user_data.sh`. The script must work without public package downloads.

## Three independent controls

| Control | Configuration | What it does |
| --- | --- | --- |
| Health and replacement | The ALB checks `GET /health` on port 8080 every 15 seconds and expects HTTP 200. The timeout is 5 seconds. | Two consecutive failures mark a previously healthy target unhealthy. EC2 Auto Scaling uses load balancer health checks with a 180-second startup grace period. |
| Capacity | Target tracking aims for 60% average CPU across the group. Minimum 2, initial 2, maximum 3. | Auto Scaling adjusts desired capacity. Terraform ignores subsequent changes to `desired_capacity` so it does not undo a scaling decision. |
| Notification | CloudWatch checks the minimum `HealthyHostCount` in two consecutive one-minute periods. | If both values are below 2, the alarm enters ALARM. Amazon SNS emails confirmed subscribers on transitions to ALARM and OK. |

## Preview the deployment

Use a sandbox AWS account, Terraform CLI and the AWS CLI. Check the provider configuration in `main.tf` and set up the matching AWS profile. This lab used `cloud-lab` in `us-east-1`. Verify that the pinned `ami_id` is still available in that region before deploying. Enter an address you control when Terraform prompts for `alert_email`.

Run these commands from the repository root. Let each command finish before entering the next.

```bash
terraform init
terraform fmt -check
terraform validate
terraform plan
terraform plan -var="enable_runtime=true"
```

| Starting point | Runtime setting | Expected plan |
| --- | --- | --- |
| Fresh account and empty state | Default `false` | Create the foundation, including networking, security groups, IAM, the launch template and SNS. |
| Existing foundation with no drift | Default `false` | No changes. |
| Same foundation with runtime absent | `true` | Add six runtime resources and expose `alb_dns_name`. |
| Same foundation with runtime deployed | `false` | Destroy the six runtime resources. The Auto Scaling group terminates its instances. |

The six resources in `runtime.tf` are the ALB, target group, HTTP listener, Auto Scaling group, scaling policy and low-healthy-hosts alarm. The group launches the EC2 instances. Each runtime resource uses `count = var.enable_runtime ? 1 : 0`.

## Running the lab

**Cost and exposure.** A live deployment creates billable resources and exposes a public HTTP endpoint. Use synthetic data. Keep Terraform state, saved plans, local variable values and credentials out of Git.

1. Review the proposed actions and confirm the account and region. To deploy, run `terraform apply -var="enable_runtime=true"` and check the new plan before approving. A command-line override applies to that invocation only.
2. Confirm the SNS email subscription if it is new. Wait for both targets to become healthy. Use `terraform output -raw alb_dns_name` to obtain the endpoint.
3. Follow the [verification steps](docs/validation.md). The launch template normally uses `user_data.sh`. I used `user_data_test.sh` only for the CPU experiment.
4. To remove the runtime, review `terraform plan -var="enable_runtime=false"` and then run `terraform apply -var="enable_runtime=false"`. Approve only the intended removals. Check that the group, instances and load balancer are gone.

Turning the runtime off leaves the foundation in place. For a full teardown, review `terraform plan -destroy` in the correct account and state before choosing whether to remove everything.

## Design trade-offs

- **Controlled image updates.** I pinned the AMI after the public latest-image parameter changed between plans. The pinned image needs an explicit patch and upgrade process.
- **Capacity ceiling.** The three-instance limit controls compute spending during scale-out. It also limits the demand the group can absorb. A production capacity limit needs workload testing.
- **Production changes.** I would add TLS, restrict public access as appropriate, protect remote state with access controls and locking, and measure request latency and error rates under realistic traffic.
