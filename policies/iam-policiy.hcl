# IAM Services Policy - Read access to specific paths

path "secret/data/database" {
  capabilities = ["read"]
}

path "secret/data/jwt" {
  capabilities = ["read"]
}

path "secret/data/oauth2" {
  capabilities = ["read"]
}

path "secret/data/aws" {
  capabilities = ["read"]
}

path "secret/data/notifications" {
  capabilities = ["read"]
}

# Allow token self-renewal
path "auth/token/renew-self" {
  capabilities = ["update"]
}

# Allow token lookup
path "auth/token/lookup-self" {
  capabilities = ["read"]
}