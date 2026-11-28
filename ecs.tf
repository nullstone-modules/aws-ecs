locals {
  cluster_name = local.resource_name
  valid_cluster_name = (
    can(regex("^(aws|ecs|fargate)", local.cluster_name))
    ? "_${local.cluster_name}"
    : local.cluster_name
  )

  valid_capacity_provider_name = (
    can(regex("^(aws|ecs|fargate)", local.resource_name))
    ? "_${local.resource_name}"
    : local.resource_name
  )
}

resource "aws_ecs_cluster" "this" {
  name = local.valid_cluster_name
  tags = local.tags

  // TODO: Enable execute command with encryption configured on logging

  setting {
    name  = "containerInsights"
    value = var.enable_container_insights ? "enabled" : "disabled"
  }
}

resource "aws_ecs_cluster_capacity_providers" "this" {
  cluster_name       = aws_ecs_cluster.this.name
  capacity_providers = [aws_ecs_capacity_provider.this.name]

  default_capacity_provider_strategy {
    base              = 1
    weight            = 100
    capacity_provider = aws_ecs_capacity_provider.this.name
  }
}

// https://docs.aws.amazon.com/AmazonECS/latest/developerguide/asg-capacity-providers.html#asg-capacity-providers-considerations
resource "aws_ecs_capacity_provider" "this" {
  name = local.valid_capacity_provider_name
  tags = local.tags

  auto_scaling_group_provider {
    auto_scaling_group_arn         = aws_autoscaling_group.this.arn
    managed_termination_protection = "ENABLED"

    // ECS drains tasks off an instance before the ASG is allowed to terminate it.
    // Without this, instances forced out by an instance refresh have their tasks killed outright.
    // https://docs.aws.amazon.com/AmazonECS/latest/developerguide/managed-instance-draining.html
    managed_draining = "ENABLED"

    managed_scaling {
      status                 = "ENABLED"
      target_capacity        = var.target_capacity
      instance_warmup_period = var.warmup_period
    }
  }
}
