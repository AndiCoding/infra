module "app" {
  source      = "../../modules/app"
  environment = "prod"

  # The promote pipeline (deploy-prod.yml in AndiCoding/andreasvaldal) runs the FastAPI image here,
  # which listens on 8000.
  api_port = 8000

  # APP_CORS_ORIGINS in deploy-prod.yml is the SWA default host only. Add andreasvaldal.com here and
  # there together at launch (AND-15).
  extra_cors_origins = []
}

output "site_url" {
  value = module.app.site_url
}

output "api_url" {
  value = module.app.api_url
}
