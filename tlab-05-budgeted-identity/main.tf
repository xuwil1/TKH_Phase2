provider "aws" {  
  region = "us-east-1"
}

# The Guardrail
resource "aws_budgets_budget" "tlab_budget" {  
  name              = "TLAB-Strict-Budget"  
  budget_type       = "COST"  
  limit_amount      = "10"  
  limit_unit        = "USD"  
  time_unit         = "MONTHLY"  

  notification {    
    comparison_operator        = "GREATER_THAN"    
    notification_type          = "ACTUAL"    
    threshold                  = 80    
    threshold_type             = "PERCENTAGE"    
    subscriber_email_addresses = ["xuwillie1@gmail.com"]  
  }
}

# The Target Identity
resource "aws_iam_user" "tlab_user" {  
  name = "tlab-service-account"
}

# SABOTAGE 1: Dangerously broad permissions attached directly to a user
resource "aws_iam_user_policy" "tlab_user_policy" {  
  name = "tlab-unrestricted-access"  
  user = aws_iam_user.tlab_user.name  

  policy = jsonencode({    
    Version = "2012-10-17"    
    Statement = [      
      {        
        Action = [          
          "ec2:*",          
          "s3:*"        
        ]        
        Effect = "Allow"        
        # BUG: Broad resource access violates least privilege
        Resource = "*"      
      }    
    ]  
  })
}

# 1. Generate a random suffix
resource "random_id" "id" {
  byte_length = 4 # Produces 8 hex characters
}

# 2. Define the S3 bucket with the dynamic name
resource "aws_s3_bucket" "secure_vault" {
  bucket = "titan-fintech-vault-wx-${random_id.id.hex}"
}

# 3. Explicitly make the bucket private
resource "aws_s3_bucket_public_access_block" "secure_vault_access" {
  bucket = aws_s3_bucket.secure_vault.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# 1. Define the Trust Policy (Assume Role Policy)
data "aws_iam_policy_document" "ec2_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

# 2. Define the IAM Role
resource "aws_iam_role" "titan_role" {
  name               = "Titan-EC2-Vault-Role"
  assume_role_policy = data.aws_iam_policy_document.ec2_trust.json
}

# 3. Define the Permissions Policy
resource "aws_iam_policy" "s3_put_policy" {
  name        = "Titan-S3-PutObject-Policy"
  description = "Allows s3:PutObject on the specific bucket"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:PutObject"]
        Resource = ["${aws_s3_bucket.secure_vault.arn}/*"]
      }
    ]
  })
}

# 4. Attach the policy to the role
resource "aws_iam_role_policy_attachment" "attach_s3_put" {
  role       = aws_iam_role.titan_role.name
  policy_arn = aws_iam_policy.s3_put_policy.arn
}



# 1. Create the Instance Profile to pass the Role to the EC2 instance
resource "aws_iam_instance_profile" "titan_instance_profile" {
  name = "Titan-EC2-Instance-Profile"
  role = aws_iam_role.titan_role.name
}
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical's official AWS account ID

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# 2. Define the EC2 Instance with the Profile attached
resource "aws_instance" "app_server" {
  ami           = data.aws_ami.ubuntu.id
  instance_type = "t2.micro"

  # Attach the IAM Instance Profile created above
  iam_instance_profile = aws_iam_instance_profile.titan_instance_profile.name

  tags = {
    Name = "Titan-Ubuntu-Vault-Server"
  }
}