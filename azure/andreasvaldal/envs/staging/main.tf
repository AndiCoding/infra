module "app" {
  source      = "../../modules/app"
  environment = "staging"

  # The deploy pipeline runs the FastAPI image here, which listens on 8000.
  api_port = 8000
}

output "site_url" {
  value = module.app.site_url
}

output "api_url" {
  value = module.app.api_url
}
