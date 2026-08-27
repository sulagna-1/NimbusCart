terraform { required_version=">= 1.6.0"
  required_providers {
    aws={source="hashicorp/aws" version="~> 5.0"}
    null={source="hashicorp/null" version="~> 3.2"}
  }
  backend "s3" { bucket="nimbuscart-tfstate-2910-eu-north-1" key="nimbuscart/terraform.tfstate" region="eu-north-1" dynamodb_table="nimbuscart-terraform-locks" encrypt=true }
}
