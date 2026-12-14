module "app" {
  source      = "../../modules/app"
  environment = "staging"
}

output "site_url" {
  value = module.app.site_url
}

output "api_url" {
  value = module.app.api_url
}
