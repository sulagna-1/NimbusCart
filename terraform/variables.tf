variable "region" { default="eu-north-1" }
variable "project" { default="nimbuscart" }
variable "key_name" { description="Existing EC2 key pair" }
variable "private_key_path" { description="Local SSH private key path" sensitive=true }
variable "db_password" { sensitive=true }
variable "backend_bucket" { default="nimbuscart-tfstate-2910-eu-north-1" }
