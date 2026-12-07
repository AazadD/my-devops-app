provider "aws" {
  access_key                  = "test"
  secret_key                  = "test"
  region                      = "us-east-1"
  s3_use_path_style           = true
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_requesting_account_id  = true

  endpoints {
    s3         = "http://localhost.localstack.cloud:4566"
    dynamodb   = "http://localhost.localstack.cloud:4566"
    lambda     = "http://localhost.localstack.cloud:4566"
    iam        = "http://localhost.localstack.cloud:4566"
    apigateway = "http://localhost.localstack.cloud:4566"
  }
}

# 1. Database (DynamoDB)
resource "aws_dynamodb_table" "tasks" {
  name         = "Tasks"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "task_id"

  attribute {
    name = "task_id"
    type = "S"
  }
}

# 2. Execution Role (IAM)
resource "aws_iam_role" "lambda_role" {
  name = "task-app-lambda-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
    }]
  })
}

# 3. Backend Compute (Lambda)
resource "aws_lambda_function" "api_handler" {
  filename         = "app.zip"
  function_name    = "task-api-handler"
  role             = aws_iam_role.lambda_role.arn
  handler          = "app.handler"
  runtime          = "python3.11"
  source_code_hash = filebase64sha256("app.zip")
}

# 4. HTTP Endpoint (API Gateway)
resource "aws_api_gateway_rest_api" "task_api" {
  name = "TaskTrackerAPI"
}

resource "aws_api_gateway_resource" "tasks_res" {
  rest_api_id = aws_api_gateway_rest_api.task_api.id
  parent_id   = aws_api_gateway_rest_api.task_api.root_resource_id
  path_part   = "tasks"
}

resource "aws_api_gateway_method" "any_method" {
  rest_api_id   = aws_api_gateway_rest_api.task_api.id
  resource_id   = aws_api_gateway_resource.tasks_res.id
  http_method   = "ANY"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "lambda_int" {
  rest_api_id             = aws_api_gateway_rest_api.task_api.id
  resource_id             = aws_api_gateway_resource.tasks_res.id
  http_method             = aws_api_gateway_method.any_method.http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = aws_lambda_function.api_handler.invoke_arn
}

resource "aws_api_gateway_deployment" "dev" {
  rest_api_id = aws_api_gateway_rest_api.task_api.id
  triggers    = { redeployment = sha1(jsonencode(aws_api_gateway_integration.lambda_int)) }
  lifecycle { create_before_destroy = true }
}

resource "aws_api_gateway_stage" "dev_stage" {
  deployment_id = aws_api_gateway_deployment.dev.id
  rest_api_id   = aws_api_gateway_rest_api.task_api.id
  stage_name    = "dev"
}

# 5. Frontend Storage (S3 Bucket)
resource "aws_s3_bucket" "frontend" {
  bucket = "task-tracker-web"
}

# Output the live API URL after deployment
output "api_url" {
  value = "http://${aws_api_gateway_rest_api.task_api.id}.execute-api.localhost.localstack.cloud:4566/dev/tasks"
}
