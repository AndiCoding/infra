data "azurerm_subscription" "current" {}

locals {
  budget_contact_emails = [
    for email in split(",", var.budget_contact_email) : trimspace(email)
    if trimspace(email) != ""
  ]

  dashboard_api_metrics = [
    {
      title         = "API Requests (Staging & Prod)"
      namespace     = "Microsoft.App/containerApps"
      resource_type = "Microsoft.App/containerApps"
      resource_name = "ca"
      suffix        = "-api"
      metric_name   = "Requests"
      aggregation   = 1 # Count
      x             = 0
      y             = 0
    },
    {
      title         = "API Failed Requests (Staging & Prod)"
      namespace     = "Microsoft.Insights/components"
      resource_type = "Microsoft.Insights/components"
      resource_name = "appi"
      suffix        = ""
      metric_name   = "requests/failed"
      aggregation   = 1 # Count
      x             = 6
      y             = 0
    },
    {
      title         = "API Latency ms (Staging & Prod)"
      namespace     = "Microsoft.App/containerApps"
      resource_type = "Microsoft.App/containerApps"
      resource_name = "ca"
      suffix        = "-api"
      metric_name   = "ResponseTime"
      aggregation   = 4 # Avg
      x             = 0
      y             = 4
    },
    {
      title         = "API Restarts (Staging & Prod)"
      namespace     = "Microsoft.App/containerApps"
      resource_type = "Microsoft.App/containerApps"
      resource_name = "ca"
      suffix        = "-api"
      metric_name   = "RestartCount"
      aggregation   = 1 # Count
      x             = 6
      y             = 4
    },
  ]

  dashboard_parts = {
    for idx, tile in local.dashboard_api_metrics : tostring(idx) => {
      position = {
        x       = tile.x
        y       = tile.y
        rowSpan = 4
        colSpan = 6
      }
      metadata = {
        inputs = [
          {
            name = "options"
            value = {
              chart = {
                metrics = [
                  for env in ["staging", "prod"] : {
                    resourceMetadata = {
                      id = "${data.azurerm_subscription.current.id}/resourceGroups/rg-${var.name}-${env}/providers/${tile.resource_type}/${tile.resource_name}-${var.name}-${env}${tile.suffix}"
                    }
                    name            = tile.metric_name
                    aggregationType = tile.aggregation
                    namespace       = tile.namespace
                    metricVisualization = {
                      displayName = "${title(env)} ${tile.metric_name}"
                    }
                  }
                ]
                title         = tile.title
                titleKind     = 1
                visualization = { chartType = 2 }
                timespan      = { relative = { duration = 86400000 } }
              }
            }
          },
          {
            name  = "sharedTimeRange"
            value = true
          }
        ]
        type = "Extension/HubsExtension/PartType/MonitorChartPart"
      }
    }
  }
}

resource "azurerm_consumption_budget_subscription" "andreasvaldal" {
  count           = length(local.budget_contact_emails) > 0 ? 1 : 0
  name            = "budget-${var.name}"
  subscription_id = data.azurerm_subscription.current.id

  amount     = var.budget_amount
  time_grain = "Monthly"

  time_period {
    start_date = var.budget_start_date
  }

  filter {
    tag {
      name   = "project"
      values = [var.name]
    }
  }

  notification {
    enabled        = true
    threshold      = 50
    operator       = "GreaterThanOrEqualTo"
    threshold_type = "Actual"
    contact_emails = local.budget_contact_emails
  }

  notification {
    enabled        = true
    threshold      = 100
    operator       = "GreaterThanOrEqualTo"
    threshold_type = "Actual"
    contact_emails = local.budget_contact_emails
  }

  notification {
    enabled        = true
    threshold      = 100
    operator       = "GreaterThanOrEqualTo"
    threshold_type = "Forecasted"
    contact_emails = local.budget_contact_emails
  }
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "law-${var.name}"
  location            = azurerm_resource_group.persistent.location
  resource_group_name = azurerm_resource_group.persistent.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  daily_quota_gb      = 0.1
  tags                = local.tags
}

resource "azurerm_monitor_action_group" "alerts" {
  name                = "ag-${var.name}-alerts"
  resource_group_name = azurerm_resource_group.persistent.name
  short_name          = "av-alerts"
  tags                = local.tags

  dynamic "email_receiver" {
    for_each = { for idx, email in local.budget_contact_emails : idx => email }
    content {
      name                    = "email-${email_receiver.key + 1}"
      email_address           = email_receiver.value
      use_common_alert_schema = true
    }
  }
}

resource "azurerm_portal_dashboard" "overview" {
  name                = "dash-${var.name}"
  resource_group_name = azurerm_resource_group.persistent.name
  location            = azurerm_resource_group.persistent.location
  tags                = merge(local.tags, { "hidden-title" = "AndreasValdal Overview" })

  dashboard_properties = jsonencode({
    lenses = {
      "0" = {
        order = 0
        parts = local.dashboard_parts
      }
    }
    metadata = {
      model = {
        timeRange = {
          value = {
            relative = {
              duration = 86400000
            }
          }
          type = "MsPortalFx.Composition.Configuration.ValueTypes.TimeRange"
        }
      }
    }
  })
}
