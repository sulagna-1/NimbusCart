# NimbusCart

NimbusCart is a working three-tier product-catalog application:

- Nginx serves the browser frontend and proxies `/api/*` requests.
- Flask/Gunicorn provides `GET /health`, `GET /items`, and `POST /items`.
- MySQL stores products in a table created automatically by the API.
- Docker Compose runs the complete stack locally.
- Terraform provisions the AWS VPCs, subnets, routing, NAT, peering, EC2, ECR, IAM, and RDS resources.

## Run locally from Ubuntu/WSL

Install Docker and the Compose plugin, then run:

```bash
chmod +x run-local.sh
./run-local.sh
```

Open <http://localhost:8081>. Add a product in the form and refresh the page to verify that MySQL persistence works.

Useful checks:

```bash
curl http://localhost:8081/api/health
curl http://localhost:8081/api/items
curl -X POST http://localhost:8081/api/items \
  -H 'Content-Type: application/json' \
  -d '{"name":"Keyboard","price":1499,"stock":8}'
docker compose logs -f
docker compose down
```

Use `docker compose down -v` only when you intentionally want to delete the local MySQL data volume.

## Deploy to AWS

Prerequisites: AWS CLI credentials, Docker, Terraform 1.6+, an EC2 key pair, and an S3/DynamoDB remote-state backend created in advance.

1. Change the unique S3 bucket name in `terraform/backend.tf` to your real backend bucket.
2. Copy and edit the variable example:

   ```bash
   cd terraform
   cp terraform.tfvars.example terraform.tfvars
   chmod 600 terraform.tfvars
   ```

3. From the Terraform directory, run the assignment-required script:

   ```bash
   cd terraform
   chmod +x ../script.sh
   ../script.sh
   ```

4. Open the `frontend_url` Terraform output and test `/api/health` and `/api/items`.

The S3 backend bucket name, SSH key, password, public IPs, resource IDs, and RDS endpoint are account-specific and are intentionally not committed.
