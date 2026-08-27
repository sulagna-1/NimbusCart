provider "aws" { region=var.region }
data "aws_availability_zones" "available" { state="available" }
data "aws_ami" "ubuntu" { most_recent=true owners=["099720109477"] filter { name="name" values=["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"] } }
locals { tags={Project=var.project} }
resource "aws_vpc" "app" { cidr_block="10.0.0.0/16" enable_dns_hostnames=true tags=merge(local.tags,{Name="app-vpc"}) }
resource "aws_vpc" "data" { cidr_block="10.1.0.0/16" enable_dns_hostnames=true tags=merge(local.tags,{Name="data-vpc"}) }
resource "aws_internet_gateway" "igw" { vpc_id=aws_vpc.app.id }
resource "aws_subnet" "web" { vpc_id=aws_vpc.app.id cidr_block="10.0.1.0/24" availability_zone=data.aws_availability_zones.available.names[0] map_public_ip_on_launch=true }
resource "aws_subnet" "app" { vpc_id=aws_vpc.app.id cidr_block="10.0.2.0/24" availability_zone=data.aws_availability_zones.available.names[0] }
resource "aws_subnet" "db_a" { vpc_id=aws_vpc.data.id cidr_block="10.1.1.0/24" availability_zone=data.aws_availability_zones.available.names[0] }
resource "aws_subnet" "db_b" { vpc_id=aws_vpc.data.id cidr_block="10.1.2.0/24" availability_zone=data.aws_availability_zones.available.names[1] }
resource "aws_eip" "nat" { domain="vpc" depends_on=[aws_internet_gateway.igw] }
resource "aws_nat_gateway" "nat" { allocation_id=aws_eip.nat.id subnet_id=aws_subnet.web.id }
resource "aws_route_table" "public" { vpc_id=aws_vpc.app.id route { cidr_block="0.0.0.0/0" gateway_id=aws_internet_gateway.igw.id } }
resource "aws_route_table_association" "web" { subnet_id=aws_subnet.web.id route_table_id=aws_route_table.public.id }
resource "aws_route_table" "private" { vpc_id=aws_vpc.app.id route { cidr_block="0.0.0.0/0" nat_gateway_id=aws_nat_gateway.nat.id } route { cidr_block="10.1.0.0/16" vpc_peering_connection_id=aws_vpc_peering_connection.peer.id } }
resource "aws_route_table_association" "app" { subnet_id=aws_subnet.app.id route_table_id=aws_route_table.private.id }
resource "aws_vpc_peering_connection" "peer" { vpc_id=aws_vpc.app.id peer_vpc_id=aws_vpc.data.id auto_accept=true }
resource "aws_route_table" "data" { vpc_id=aws_vpc.data.id route { cidr_block="10.0.0.0/16" vpc_peering_connection_id=aws_vpc_peering_connection.peer.id } }
resource "aws_route_table_association" "db_a" { subnet_id=aws_subnet.db_a.id route_table_id=aws_route_table.data.id }
resource "aws_route_table_association" "db_b" { subnet_id=aws_subnet.db_b.id route_table_id=aws_route_table.data.id }
resource "aws_security_group" "web" { vpc_id=aws_vpc.app.id ingress { from_port=80 to_port=80 protocol="tcp" cidr_blocks=["0.0.0.0/0"] } ingress { from_port=22 to_port=22 protocol="tcp" cidr_blocks=["0.0.0.0/0"] } egress { from_port=0 to_port=0 protocol="-1" cidr_blocks=["0.0.0.0/0"] } }
resource "aws_security_group" "app" { vpc_id=aws_vpc.app.id ingress { from_port=8080 to_port=8080 protocol="tcp" security_groups=[aws_security_group.web.id] } ingress { from_port=22 to_port=22 protocol="tcp" security_groups=[aws_security_group.web.id] } egress { from_port=0 to_port=0 protocol="-1" cidr_blocks=["0.0.0.0/0"] } }
resource "aws_security_group" "db" { vpc_id=aws_vpc.data.id ingress { from_port=3306 to_port=3306 protocol="tcp" cidr_blocks=["10.0.2.0/24"] } }
resource "aws_db_subnet_group" "db" { name="nimbuscart-db-subnets" subnet_ids=[aws_subnet.db_a.id,aws_subnet.db_b.id] }
resource "aws_db_instance" "db" { identifier="nimbuscart-db" engine="mysql" instance_class="db.t3.micro" allocated_storage=20 db_name="nimbuscart" username="nimbus" password=var.db_password db_subnet_group_name=aws_db_subnet_group.db.name vpc_security_group_ids=[aws_security_group.db.id] publicly_accessible=false skip_final_snapshot=true }
resource "aws_ecr_repository" "api" { name="nimbuscart-api" force_delete=true }
resource "aws_iam_role" "ec2" { name="nimbuscart-ec2-role" assume_role_policy=jsonencode({Version="2012-10-17",Statement=[{Effect="Allow",Principal={Service="ec2.amazonaws.com"},Action="sts:AssumeRole"}]}) }
resource "aws_iam_role_policy_attachment" "ecr" { role=aws_iam_role.ec2.name policy_arn="arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly" }
resource "aws_iam_instance_profile" "ec2" { name="nimbuscart-profile" role=aws_iam_role.ec2.name }
resource "aws_instance" "web" { ami=data.aws_ami.ubuntu.id instance_type="t3.micro" subnet_id=aws_subnet.web.id vpc_security_group_ids=[aws_security_group.web.id] key_name=var.key_name tags=merge(local.tags,{Name="nimbuscart-web"})
  connection { type="ssh" user="ubuntu" private_key=file(var.private_key_path) host=self.public_ip }
  provisioner "file" { source="../app/frontend/" destination="/tmp/frontend" }
  provisioner "remote-exec" { inline=["sudo apt-get update","sudo apt-get install -y nginx","sudo cp /tmp/frontend/index.html /var/www/html/index.html","sudo systemctl enable --now nginx"] }
}
resource "aws_instance" "app" { ami=data.aws_ami.ubuntu.id instance_type="t3.micro" subnet_id=aws_subnet.app.id vpc_security_group_ids=[aws_security_group.app.id] key_name=var.key_name iam_instance_profile=aws_iam_instance_profile.ec2.name tags=merge(local.tags,{Name="nimbuscart-app"})
  connection { type="ssh" user="ubuntu" private_key=file(var.private_key_path) host=self.private_ip bastion_host=aws_instance.web.public_ip bastion_user="ubuntu" bastion_private_key=file(var.private_key_path) }
  provisioner "remote-exec" { inline=["sudo apt-get update","sudo apt-get install -y docker.io awscli","sudo systemctl enable --now docker","aws ecr get-login-password --region ${var.region} | sudo docker login --username AWS --password-stdin ${aws_ecr_repository.api.repository_url}","sudo docker run -d --restart always -p 8080:8080 -e DB_HOST=${aws_db_instance.db.address} -e DB_USER=nimbus -e DB_PASSWORD='${var.db_password}' -e DB_NAME=nimbuscart ${aws_ecr_repository.api.repository_url}:latest"] }
  depends_on=[null_resource.build_push,aws_db_instance.db,aws_nat_gateway.nat]
}
resource "null_resource" "build_push" { triggers={dockerfile=filesha256("../app/api/Dockerfile"),source=filesha256("../app/api/app.py")}
  provisioner "local-exec" { command="aws ecr get-login-password --region ${var.region} | docker login --username AWS --password-stdin ${aws_ecr_repository.api.repository_url} && docker build -t ${aws_ecr_repository.api.repository_url}:latest ../app/api && docker push ${aws_ecr_repository.api.repository_url}:latest" }
  depends_on=[aws_ecr_repository.api]
}
resource "null_resource" "configure_web" {
  triggers={web_id=aws_instance.web.id,app_private_ip=aws_instance.app.private_ip,config=filesha256("../app/frontend/nginx.conf")}
  connection { type="ssh" user="ubuntu" private_key=file(var.private_key_path) host=aws_instance.web.public_ip }
  provisioner "remote-exec" { inline=["sudo sed 's/APP_PRIVATE_IP/${aws_instance.app.private_ip}/g' /tmp/frontend/nginx.conf | sudo tee /etc/nginx/sites-available/default >/dev/null","sudo nginx -t","sudo systemctl restart nginx"] }
  depends_on=[aws_instance.web,aws_instance.app]
}
