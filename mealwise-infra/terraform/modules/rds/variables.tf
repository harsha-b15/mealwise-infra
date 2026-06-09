variable "app_name" {
  type = string
}

variable "environment" {
  type = string
}

variable "db_name" {
  type    = string
  default = "mealwise"
}

variable "db_instance_class" {
  type    = string
  default = "db.t3.micro"
}

variable "private_subnet_ids" {
  type = list(string)
}

variable "rds_sg_id" {
  type = string
}
