data "terraform_remote_state" "db" {
  backend = "s3"
  config = {
    bucket = var.db_remote_state_bucket
    key = var.db_remote_state_key
    region = "eu-west-2"
  }
}

data "aws_vpc" "default" {
    default = true
}

data "aws_subnets" "default" {
  filter {
    name = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

locals {
  http_port = 80
  any_port = 0
  any_protocol = "-1"
  tcp_protocol = "tcp"
  any_cidr = "0.0.0.0/0"
  any_cidr_list = ["0.0.0.0/0"]
}

resource "aws_launch_template" "example" {
  name = "tf-up-running-launch-template"
  image_id           = var.ami
  instance_type = var.instance_type
  vpc_security_group_ids = [aws_security_group.instance.id]

  user_data = base64encode(templatefile("${path.module}/user-data.sh", {
    server_port = var.server_port
    server_text = var.server_text
    db_address = data.terraform_remote_state.db.outputs.address
    db_port = data.terraform_remote_state.db.outputs.port
  }))

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_vpc_security_group_ingress_rule" "name" {
  security_group_id = aws_security_group.instance.id
  cidr_ipv4 = local.any_cidr
  from_port = var.server_port
  to_port = var.server_port
  ip_protocol = local.tcp_protocol
}

resource "aws_vpc_security_group_egress_rule" "name" {
  security_group_id = aws_security_group.instance.id
  cidr_ipv4 = local.any_cidr
  ip_protocol = local.any_protocol
}

resource "aws_security_group" "instance" {
    name = "${var.cluster_name}-instances"
    vpc_id = data.aws_vpc.default.id
}

resource "aws_autoscaling_group" "example" {
  name = "${var.cluster_name}-${aws_launch_template.example.name}"
  launch_template {
    id = aws_launch_template.example.id
  }

  min_size = var.min_size
  max_size = var.max_size
  vpc_zone_identifier = data.aws_subnets.default.ids
  target_group_arns = [aws_lb_target_group.asg.arn]
  health_check_type = "ELB"
  min_elb_capacity = var.min_size

  lifecycle {
    create_before_destroy = true
  }

  tag {
    key = "Name"
    value = "${var.cluster_name}-instance"
    propagate_at_launch = true
  }

  dynamic "tag" {
    for_each = {
      for key, value in var.custom_tags:
      key => upper(value)
      if key != "Name"
    }
    content {
      key = tag.key
      value = tag.value
      propagate_at_launch = true
    }
  }
}

resource "aws_autoscaling_schedule" "scale_out" {
  count = var.enable_autoscaling ? 1 : 0
  scheduled_action_name = "scale-out-business-hours"
  autoscaling_group_name = aws_autoscaling_group.example.name
  min_size = 2
  max_size = 10
  desired_capacity = 10
  recurrence = "0 9 * * *"
}

resource "aws_autoscaling_schedule" "scale_in" {
  count = var.enable_autoscaling ? 1 : 0
  scheduled_action_name = "scale-in-out-of-hours"
  autoscaling_group_name = aws_autoscaling_group.example.name
  min_size = 2
  max_size = 10
  desired_capacity = 2
  recurrence = "0 17 * * *"
}

resource "aws_lb" "example" {
    name = "${var.cluster_name}-lb"
    load_balancer_type = "application"
    subnets = data.aws_subnets.default.ids
    security_groups = [aws_security_group.alb.id]
}

resource "aws_alb_listener" "example" {
  load_balancer_arn = aws_lb.example.arn
  port = local.http_port
  protocol = "HTTP"
  default_action {
    type = "fixed-response"

    fixed_response {
      content_type = "text/plain"
      message_body = "404: page not found"
      status_code = 404
    }
  }
}

resource "aws_alb_listener_rule" "asg" {
    listener_arn = aws_alb_listener.example.arn
    priority = 100

    condition {
      path_pattern {
        values = ["*"]
      }
    }  
    action {
      type = "forward"
      target_group_arn = aws_lb_target_group.asg.arn
    }
}

resource "aws_security_group" "alb" {
  name = "${var.cluster_name}-alb"
}

resource "aws_security_group_rule" "allow_http_inbound" {
  type = "ingress"
  security_group_id = aws_security_group.alb.id
  from_port = local.http_port
  to_port = local.http_port
  protocol = local.tcp_protocol
  cidr_blocks = local.any_cidr_list
}

resource "aws_security_group_rule" "allow_all_outbound" {
  type = "egress"
  security_group_id = aws_security_group.alb.id
  from_port = local.any_port
  to_port = local.any_port
  protocol = local.any_protocol
  cidr_blocks = local.any_cidr_list
}

resource "aws_lb_target_group" "asg" {
  name = "${var.cluster_name}-asg"
  port = var.server_port
  protocol = "HTTP"
  vpc_id = data.aws_vpc.default.id

  health_check {
    path = "/"
    protocol = "HTTP"
    matcher = "200"
    interval = 15
    timeout = 3
    healthy_threshold = 2
    unhealthy_threshold = 2
  }
}