output "app_url" {
  description = "TaskFlow web entry point provisioned by Terraform"
  value       = "http://localhost:${var.web_host_port}"
}

output "health_endpoint" {
  description = "Backend health check proxied through the web container"
  value       = "http://localhost:${var.web_host_port}/health"
}

output "web_host_port" {
  description = "Published host port of the web container"
  value       = var.web_host_port
}

output "network_name" {
  description = "Terraform-managed bridge network"
  value       = docker_network.app.name
}

output "container_ips" {
  description = "Container IPs on the Terraform-managed network"
  value = {
    for c in [docker_container.frontend, docker_container.backend, docker_container.postgres, docker_container.redis] :
    c.name => c.network_data[0].ip_address
  }
}
