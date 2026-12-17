variable "region" {
  description = "AWS region"
  type        = string
  default     = "ca-central-1"
}

variable "name" {
  description = "Prefix used in resource names"
  type        = string
  default     = "shop"
}

variable "vpc_cidr" {
  description = "CIDR block of the VPC"
  type        = string
  default     = "10.2.0.0/16"
}
