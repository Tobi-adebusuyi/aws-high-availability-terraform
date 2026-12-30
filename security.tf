resource "aws_security_group" "alb" {
  name        = "project-1-alb-sg"
  description = "Security group for our load balancer"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "project-1-alb-sg"
  }
}

resource "aws_security_group" "app" {
  name        = "project-1-app-sg"
  description = "Security group for protecting our application servers"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "project-1-app-sg"
  }
}


resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  security_group_id = aws_security_group.alb.id

  cidr_ipv4   = "0.0.0.0/0"
  from_port   = 80
  to_port     = 80
  ip_protocol = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "alb_to_app" {
  security_group_id            = aws_security_group.alb.id
  referenced_security_group_id = aws_security_group.app.id
  from_port                    = 8080
  to_port                      = 8080
  ip_protocol                  = "tcp"
}


resource "aws_vpc_security_group_ingress_rule" "app_from_alb" {
  security_group_id            = aws_security_group.app.id
  referenced_security_group_id = aws_security_group.alb.id

  from_port   = 8080
  to_port     = 8080
  ip_protocol = "tcp"
}
