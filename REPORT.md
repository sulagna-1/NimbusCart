# NimbusCart Project Report

Technology choice: Flask REST API, MySQL RDS, Nginx frontend, Docker, Terraform.

## Manual networking answers
1. Without the return route in data-vpc, the request reaches RDS but the response has no route back to 10.0.0.0/16, so the TCP handshake times out.
2. The DB needs no NAT because VPC peering supplies private reachability. Reachable-from means it accepts traffic on private routes; initiate means it starts outbound internet sessions, which the DB does not require.

## Conceptual answers
1. An RDS DB subnet group must cover at least two AZs so RDS has valid placement/failover capacity; creation fails validation otherwise.
2. Peering is simple for two VPCs but non-transitive and becomes a mesh. Use Transit Gateway when many VPCs/accounts require centralized routing.
3. The private app instance reaches ECR through its default route to the NAT Gateway; the NAT uses its EIP and IGW. The IAM instance role supplies temporary credentials.
4. A restrictive NACL that omits ephemeral return ports can allow the inbound DB request but drop the response; security groups automatically permit return traffic.
5. Terraform cannot model or roll back arbitrary local-exec side effects, so it is discouraged. Here a content-hash trigger makes the image build repeatable enough for a training exercise, while ECR remains Terraform-managed.
6. The S3 backend cannot store the state that creates its own bucket before that bucket exists. Bootstrapping backend resources separately avoids this circular dependency.
