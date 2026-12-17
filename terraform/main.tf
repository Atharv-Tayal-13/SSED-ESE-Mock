locals {
  common_labels = {
    "project"     = "taskflow"
    "course"      = "ai316b"
    "environment" = var.environment
    "managed-by"  = "terraform"
  }
}

# Secrets are generated at apply time and only live in the (git-ignored) state file
resource "random_password" "db" {
  length  = 24
  special = false
}

resource "random_password" "jwt" {
  length  = 48
  special = false
}

# ---------------------------------------------------------------------------
# Networking
# ---------------------------------------------------------------------------
resource "docker_network" "app" {
  name   = "${var.name_prefix}-net"
  driver = "bridge"

  ipam_config {
    subnet  = var.network_subnet
    gateway = cidrhost(var.network_subnet, 1)
  }

  dynamic "labels" {
    for_each = local.common_labels
    content {
      label = labels.key
      value = labels.value
    }
  }
}

resource "docker_volume" "pgdata" {
  name = "${var.name_prefix}-pgdata"

  dynamic "labels" {
    for_each = local.common_labels
    content {
      label = labels.key
      value = labels.value
    }
  }
}

# ---------------------------------------------------------------------------
# Images (keep_locally so destroy never removes images shared with other labs)
# ---------------------------------------------------------------------------
resource "docker_image" "postgres" {
  name         = "postgres:16.6-alpine"
  keep_locally = true
}

resource "docker_image" "redis" {
  name         = "redis:7.4.2-alpine"
  keep_locally = true
}

resource "docker_image" "backend" {
  name         = "${var.registry}/ssed-backend:${var.app_version}"
  keep_locally = true
}

resource "docker_image" "frontend" {
  name         = "${var.registry}/ssed-frontend:${var.app_version}"
  keep_locally = true
}

# ---------------------------------------------------------------------------
# Compute (containers)
# ---------------------------------------------------------------------------
resource "docker_container" "postgres" {
  name    = "${var.name_prefix}-postgres"
  image   = docker_image.postgres.image_id
  restart = "unless-stopped"
  wait    = true

  env = [
    "POSTGRES_DB=${var.db_name}",
    "POSTGRES_USER=${var.db_user}",
    "POSTGRES_PASSWORD=${random_password.db.result}",
  ]

  healthcheck {
    test     = ["CMD-SHELL", "pg_isready -U ${var.db_user} -d ${var.db_name}"]
    interval = "5s"
    timeout  = "5s"
    retries  = 10
  }

  volumes {
    volume_name    = docker_volume.pgdata.name
    container_path = "/var/lib/postgresql/data"
    read_only      = false
  }

  volumes {
    host_path      = abspath("${path.module}/../backend/db/init.sql")
    container_path = "/docker-entrypoint-initdb.d/init.sql"
    read_only      = true
  }

  networks_advanced {
    name    = docker_network.app.name
    aliases = ["postgres"]
  }

  dynamic "labels" {
    for_each = merge(local.common_labels, { "tier" = "database" })
    content {
      label = labels.key
      value = labels.value
    }
  }
}

resource "docker_container" "redis" {
  name    = "${var.name_prefix}-redis"
  image   = docker_image.redis.image_id
  restart = "unless-stopped"
  wait    = true

  healthcheck {
    test     = ["CMD", "redis-cli", "ping"]
    interval = "5s"
    timeout  = "3s"
    retries  = 10
  }

  networks_advanced {
    name    = docker_network.app.name
    aliases = ["redis"]
  }

  dynamic "labels" {
    for_each = merge(local.common_labels, { "tier" = "cache" })
    content {
      label = labels.key
      value = labels.value
    }
  }
}

resource "docker_container" "backend" {
  name    = "${var.name_prefix}-backend"
  image   = docker_image.backend.image_id
  restart = "unless-stopped"
  wait    = true

  env = [
    "PORT=3000",
    "DATABASE_URL=postgresql://${var.db_user}:${random_password.db.result}@postgres:5432/${var.db_name}",
    "REDIS_URL=redis://redis:6379",
    "JWT_SECRET=${random_password.jwt.result}",
  ]

  # No ports block: the API stays internal to the bridge network
  networks_advanced {
    name    = docker_network.app.name
    aliases = ["backend"]
  }

  dynamic "labels" {
    for_each = merge(local.common_labels, { "tier" = "backend" })
    content {
      label = labels.key
      value = labels.value
    }
  }

  depends_on = [docker_container.postgres, docker_container.redis]
}

resource "docker_container" "frontend" {
  name    = "${var.name_prefix}-frontend"
  image   = docker_image.frontend.image_id
  restart = "unless-stopped"
  wait    = true

  env = ["BACKEND_UPSTREAM=backend:3000"]

  ports {
    internal = 80
    external = var.web_host_port
  }

  networks_advanced {
    name    = docker_network.app.name
    aliases = ["frontend"]
  }

  dynamic "labels" {
    for_each = merge(local.common_labels, { "tier" = "frontend", "config-revision" = var.config_revision })
    content {
      label = labels.key
      value = labels.value
    }
  }

  depends_on = [docker_container.backend]
}
