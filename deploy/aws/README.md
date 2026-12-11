# Host Afterframe on AWS

The CloudFormation stack runs Rails and Caddy on one EC2 `t3.micro` with a 15 GB encrypted EBS root disk, one Elastic IP, and no load balancer or RDS database. SQLite ratings persist across container restarts on that instance. Access for maintenance is through Systems Manager Session Manager. No SSH port is opened.

Check your account’s [AWS Free Tier and EC2 eligibility](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/ec2-free-tier-usage.html) before creating the stack. Compute, EBS, public IPv4, and any optional S3 storage are metered. Coverage depends on your plan, credits, usage, and region.

## Prepare the hostname and Google sign-in

1. Choose an HTTPS hostname you control, such as `watch.example.org`.
2. Create a Google OAuth **Web application** client with authorized redirect URI `https://watch.example.org/auth/google_oauth2/callback`. If the OAuth app is in testing, add your Google account as a test user. [Google OAuth setup](https://developers.google.com/identity/protocols/oauth2/web-server)
3. In AWS Systems Manager Parameter Store in your deployment region, create two **Standard SecureString** parameters using the default AWS-managed key, `/afterframe/google-client-id` and `/afterframe/google-client-secret`. Enter each value in the AWS console.

For the trained recommendations, use the website's catalog exporter and upload its generated `catalog.json` to a private S3 bucket using SSE-S3 encryption. Pass `CatalogBucket` and optionally `CatalogKey` when deploying. Omit them to use the built-in starter catalog.

## Deploy

Run from the repository root with an authenticated AWS CLI and the selected region configured.

```bash
aws cloudformation deploy \
  --stack-name afterframe \
  --template-file deploy/aws/stack.yml \
  --capabilities CAPABILITY_IAM \
  --parameter-overrides AppHost=watch.example.org

aws cloudformation describe-stacks --stack-name afterframe \
  --query 'Stacks[0].Outputs' --output table
```

Add a DNS `A` record for the hostname pointing at `PublicIp`. Once DNS resolves, Caddy provisions HTTPS. Open the application URL and test Google sign-in. The EC2 bootstrap can continue after CloudFormation finishes creating the stack.

## Update or troubleshoot

Open the instance in Systems Manager Session Manager and run:

```bash
sudo git -C /opt/afterframe/source pull --ff-only
sudo bash /opt/afterframe/source/deploy/aws/run.sh
sudo docker logs --tail 100 afterframe-app
sudo docker logs --tail 100 afterframe-proxy
```

For bootstrap errors, inspect `/var/log/cloud-init-output.log`. If a stack is no longer needed, back up ratings before deleting it. Stack deletion releases the Elastic IP and deletes the instance disk, including the ratings database. The separately created SSM parameters and optional S3 object are managed independently.
