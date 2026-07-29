provider "aws" {  
  region = "us-east-1"  
}  
  
resource "aws_s3_bucket" "vulnerable_vault" {  
  bucket = "tkh-exposed-vault-${random_id.id.hex}"  
  acl    = "public-read"  
}  
#resource "aws_s3_bucket_public_access_block" "example" {
#  bucket                  = aws_s3_bucket.vulnerable_vault.id
#  block_public_acls       = true
#  block_public_policy     = true
#  ignore_public_acls      = true
#  restrict_public_buckets = true
#}  
resource "random_id" "id" {  
  byte_length = 4  
}  
