variable "cluster_name" {
  description = "Name for all the resources in the cluster"
  type = string
}

variable "db_remote_state_bucket" {
  description = "Name of the S3 bucket used to store the remote state of the database"
  type = string
}

variable "db_remote_state_key" {
  description = "File path on S3 for the remote state of the database"
  type = string
}

variable "ami" {
  description = "AMI to run in the cluster"
  type = string
  default = "ami-002aab1cab5a08e35"
}

variable "server_text" {
  description = "The text dispalyed on the web server"
  type = string
  default = "Hello World"
}
variable "server_port" {
  description = "Port number for the web server"
  type = number
  # default = 80
}

variable "instance_type" {
  description = "EC2 instance type for the web servers"
  type = string
  # default = "t3.micro"
}

variable "min_size" {
  description = "Min size of EC2 instances in the ASG"
  type = number
  # default = 2
}

variable "max_size" {
  description = "Max size of EC2 instances in the ASG"
  type = number
  # default = 10
}

variable "custom_tags" {
  description = "Custom tags for all EC2 instances in the ASG"
  type = map(string)
  default = {}
}

variable "enable_autoscaling" {
  description = "If set to true, enable autoscaling"
  type = bool
}