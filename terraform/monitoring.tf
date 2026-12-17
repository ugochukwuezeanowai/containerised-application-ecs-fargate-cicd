variable "alert_email" {
  description = "Email address that receives alarm notifications. Not stored in the repository: pass it with TF_VAR_alert_email."
  type        = string
}

# ---------- SNS topic for alarms ----------
resource "aws_sns_topic" "alerts" {
  name = "shop-alerts"
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# ---------- Alarms ----------
resource "aws_cloudwatch_metric_alarm" "unhealthy" {
  for_each            = toset(["product", "cart"])
  alarm_name          = "shop-${each.key}-unhealthy-targets"
  alarm_description   = "At least one ${each.key} target is failing its health check"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "UnHealthyHostCount"
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 2
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  dimensions = {
    LoadBalancer = aws_lb.shop.arn_suffix
    TargetGroup  = aws_lb_target_group.svc[each.key].arn_suffix
  }
  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_metric_alarm" "alb_5xx" {
  alarm_name          = "shop-alb-5xx-errors"
  alarm_description   = "The load balancer itself returned 5XX errors"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "HTTPCode_ELB_5XX_Count"
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 2
  threshold           = 5
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  dimensions          = { LoadBalancer = aws_lb.shop.arn_suffix }
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]
}

# ---------- Dashboard ----------
locals {
  cpu_metrics = [for s in ["product", "cart"] : ["AWS/ECS", "CPUUtilization", "ClusterName", "shop-cluster", "ServiceName", "shop-${s}"]]
  mem_metrics = [for s in ["product", "cart"] : ["AWS/ECS", "MemoryUtilization", "ClusterName", "shop-cluster", "ServiceName", "shop-${s}"]]
  healthy_metrics = [for s in ["product", "cart"] :
    ["AWS/ApplicationELB", "HealthyHostCount", "TargetGroup", aws_lb_target_group.svc[s].arn_suffix, "LoadBalancer", aws_lb.shop.arn_suffix]]
}

resource "aws_cloudwatch_dashboard" "shop" {
  dashboard_name = "shop-dashboard"
  dashboard_body = jsonencode({
    widgets = [
      { type = "metric", x = 0, y = 0, width = 12, height = 6, properties = {
        title = "CPU utilisation (%)", region = var.region, stat = "Average", period = 60, metrics = local.cpu_metrics } },
      { type = "metric", x = 12, y = 0, width = 12, height = 6, properties = {
        title = "Memory utilisation (%)", region = var.region, stat = "Average", period = 60, metrics = local.mem_metrics } },
      { type = "metric", x = 0, y = 6, width = 8, height = 6, properties = {
        title = "Healthy targets", region = var.region, stat = "Minimum", period = 60, metrics = local.healthy_metrics } },
      { type = "metric", x = 8, y = 6, width = 8, height = 6, properties = {
        title = "Requests", region = var.region, stat = "Sum", period = 60,
        metrics = [["AWS/ApplicationELB", "RequestCount", "LoadBalancer", aws_lb.shop.arn_suffix]] } },
      { type = "metric", x = 16, y = 6, width = 8, height = 6, properties = {
        title = "Load balancer 5XX errors", region = var.region, stat = "Sum", period = 60,
        metrics = [["AWS/ApplicationELB", "HTTPCode_ELB_5XX_Count", "LoadBalancer", aws_lb.shop.arn_suffix]] } },
    ]
  })
}
