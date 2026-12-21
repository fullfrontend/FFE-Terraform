variable "state_passphrase" {
  type        = string
  sensitive   = true
  description = "Secret SOPS dédié au chiffrement de l’état et des plans."
}

terraform {
  required_version = ">= 1.10.0"
  backend "s3" {
    bucket                      = "tofu-state-ffe"
    key                         = "${var.app_env}/terraform.tfstate"
    region                      = "fra1"
    endpoints                   = { s3 = "https://fra1.digitaloceanspaces.com" }
    use_lockfile                = true
    skip_credentials_validation = true
    skip_metadata_api_check     = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_s3_checksum            = true
  }
  encryption {
    key_provider "pbkdf2" "state" {
      passphrase = var.state_passphrase
    }
    method "aes_gcm" "state" {
      keys = key_provider.pbkdf2.state
    }
    state {
      method   = method.aes_gcm.state
      enforced = true
    }
    plan {
      method   = method.aes_gcm.state
      enforced = true
    }
  }
}
