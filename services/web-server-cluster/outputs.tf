output "alb_dns_name" {
  value = aws_lb.example.dns_name
  description = "DNS name of the load balancer"
}

output "asg_name" {
  value = aws_autoscaling_group.example.name
  description = "Name of the ASG"
}

output "alb_sg_id" {
 value = aws_security_group.alb.id
 description = "ID of the SG for the ALB" 
}