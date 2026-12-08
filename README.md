# AWS Interview Labs

Hands-on AWS labs built with Terraform, in us-east-2.

## Lab 1: VPC (lab1-vpc)
- VPC 10.10.0.0/16 across two availability zones
- 2 public subnets routed to an internet gateway, 2 private subnets with no internet route
- Security group with HTTPS in, all out
- Subnets created with `for_each` over a map, so adding one doesn't shift the others
- `default_tags` on the provider puts Project, Owner and ManagedBy on every resource

## Lab 2: EC2 with no SSH (lab2-ec2)
- Amazon Linux 2023, AMI ID read from the public SSM parameter
- Access only through SSM Session Manager: no key pair, no port 22
- IAM role with AmazonSSMManagedInstanceCore
- IMDSv2 required, encrypted gp3 root disk
- nginx installed by user-data
- Reads VPC and subnet IDs from Lab 1 with `terraform_remote_state`

## How to run
~~~bash
cd lab1-vpc && terraform init && terraform apply
cd ../lab2-ec2
echo 'my_ip = "YOUR_PUBLIC_IP"' > terraform.tfvars
terraform init && terraform apply
aws ssm start-session --target <instance_id>
terraform destroy
~~~

## Notes
- Local state is used for practice. In a team setup, state goes in S3 with locking, split per account and environment.
- No NAT Gateway, to keep cost at zero. Private subnets would use a NAT Gateway or VPC endpoints in real use.

## Lab 3: Connecting two VPCs (lab3-tgw)
- Second VPC (10.20.0.0/16) and a test server in each VPC
- Transit Gateway version is in `tgw-version.tf.example`. On this account `CreateTransitGateway` is blocked by an explicit deny in a service control policy, which no IAM role inside the account can override
- Working version uses VPC peering, with routes added in both directions as separate `aws_route` resources
- Tested by pinging from server A (reached through SSM) to server B's private IP

## Lab 6: Python and boto3 (lab6-python)
- `vpc_inventory.py`: VPCs and subnets with CIDRs across regions, flags overlapping VPC ranges, skips regions it can't access
- `cost_check.py`: read-only report of unattached EBS volumes, gp2 volumes, idle Elastic IPs and stopped instances
- Uses paginators; credentials come from the CLI login, nothing hard-coded

## Lab 5: Terraform pipeline (lab5-bootstrap, lab5-network, .github/workflows)
- GitHub Actions gets into AWS through OIDC, with no access keys stored in GitHub
- The role's trust policy matches the token `sub` with GitHub's immutable owner and repo IDs, for pull requests and the main branch only. This was found by checking the failed `AssumeRoleWithWebIdentity` call in CloudTrail
- State is in S3 with versioning, encryption, public access blocked, and native S3 lockfile locking (no DynamoDB table)
- On a PR the pipeline runs fmt, validate and plan, and writes the plan to the run summary. On merge to main it applies that same plan file
- A concurrency group stops two applies running at once

## Lab 9: Multi-provider Terraform (lab9-multiprovider, lab9-multicloud)
- One VPC module with no provider block, called twice from the root: default AWS provider (us-east-2) and an aliased provider (us-west-2) passed in with `providers = { aws = aws.west }`
- The us-west-2 plan fails on this account because a region-restriction SCP denies `ec2:DescribeAvailabilityZones`. Data sources read during plan, so a region block breaks plan, not just apply
- `lab9-multicloud`: Azure VNet/NSG, GCP VPC/subnet/Cloud Router/firewall, OCI VCN/subnet/DRG, checked with `terraform validate` only

## Lab 7: Office-hours scheduler (lab7-scheduler)
- Lambda stops servers tagged `Schedule = office-hours` at 7 PM and starts them at 8 AM, weekdays, Pacific time, run by EventBridge Scheduler
- The IAM policy only allows stop and start on instances with that tag (`aws:ResourceTag` condition), so a bug can't stop untagged servers
- Running 55 of 168 hours a week cuts those servers' compute cost by about two thirds

## Lab 10: DNS and API scripts (lab10-dns)
- Private Route 53 zone `lab.internal` attached to the Lab 1 VPC
- `dns_records.py`: list, UPSERT and DELETE A records with boto3, validates IPs, waits for INSYNC, comments every change batch for CloudTrail
- `ip_ranges.py`: pulls AWS's published IP ranges with `requests` (timeout, retries with backoff), filters by service and region, or checks whether an IP belongs to AWS. Useful for firewall allowlists
