variable "region" {
  type    = string
  default = "us-east-2"
}
variable "alumno" {
  type    = string
  default = "felix-ana"
}
variable "vpc_cidr" {
  type    = string
  default = "10.1.0.0/16"
}
variable "kubernetes_version" {
  type    = string
  default = "1.36"
}
variable "node_instance_type" {
  description = "c7i-flex.large: t3.small only fits 11 pods per node"
  type        = string
  default     = "c7i-flex.large"
  validation {
    condition     = contains(["c7i-flex.large", "t3.small"], var.node_instance_type)
    error_message = "Only c7i-flex.large or t3.small are allowed."
  }
}
variable "db_instance_class" {
  type    = string
  default = "db.t4g.micro"
}
variable "alert_email" {
  description = "Receives the SNS alarms and the budget alert"
  type        = string
}
variable "create_github_oidc" {
  description = "false when another stack of this account already created the GitHub OIDC provider"
  type        = bool
  default     = true
}
variable "github_owner" {
  type    = string
  default = "anafelix21"
}
variable "github_owner_id" {
  type    = string
  default = "224362049"
}
variable "github_repo" {
  type    = string
  default = "s13_tarea"
}
variable "github_repo_id" {
  type    = string
  default = "1482978803"
}
