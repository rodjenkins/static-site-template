output "state_bucket" {
  description = "Name of the Terraform state bucket. make init computes the same name, so nothing needs copying."
  value       = aws_s3_bucket.state.id
}
