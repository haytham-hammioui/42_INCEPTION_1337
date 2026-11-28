COMPOSE = docker compose -f srcs/docker-compose.yml
DATA_PATH = $(HOME)/data
DOMAIN = hhammiou.42.fr

GREEN = \033[0;32m
YELLOW = \033[0;33m
RED = \033[0;31m
RESET = \033[0m

.PHONY: all prepare config build up start stop restart down status logs images clean fclean help

all: up

prepare:
	@echo "$(GREEN)Preparing Inception...$(RESET)"
	@mkdir -p $(DATA_PATH)/mariadb $(DATA_PATH)/wordpress
	@test -f srcs/.env || (echo "$(RED)Missing srcs/.env$(RESET)"; exit 1)
	@for name in db_password wp_admin_password wp_user_password ftp_password; do \
		test -s secrets/$$name.txt || { \
			echo "$(RED)Missing or empty secret: $$name$(RESET)"; \
			exit 1; \
		}; \
	done
	@echo "$(GREEN)Preparation completed.$(RESET)"

config: prepare
	@$(COMPOSE) config --quiet
	@echo "$(GREEN)Compose configuration valid.$(RESET)"

build: config
	@echo "$(GREEN)Building Docker images...$(RESET)"
	@$(COMPOSE) build

up: config
	@echo "$(GREEN)Starting Inception...$(RESET)"
	@$(COMPOSE) up -d --build

# Start existing containers
start:
	@$(COMPOSE) start

# Stop containers without removing them
stop:
	@$(COMPOSE) stop

# Restart services
restart:
	@$(COMPOSE) restart

# Stop and remove containers/networks
# Persistent volumes are preserved
down:
	@$(COMPOSE) down

status:
	@$(COMPOSE) ps -a

logs:
	@$(COMPOSE) logs -f $(SERVICE)

images:
	@docker image ls


# Stop and remove containers/networks.
# Keep named volumes, database and WordPress files.
clean: down
	@echo "$(GREEN)Cleanup complete!$(RESET)"
	@echo "$(GREEN)Containers removed; persistent data preserved.$(RESET)"

# FULL RESET: Remove containers, volumes, images and stored data.
# DANGER: Permanently deletes the WordPress website and database.
# Usage: make fclean CONFIRM=YES
fclean:
	@if [ "$(CONFIRM)" != "YES" ]; then \
		echo "$(RED)WARNING: This will permanently delete Inception data!$(RESET)"; \
		echo "Database: $(DATA_PATH)/mariadb"; \
		echo "WordPress: $(DATA_PATH)/wordpress"; \
		echo "Run: make fclean CONFIRM=YES"; \
		exit 1; \
	fi
	@echo "$(RED)Stopping and removing Inception containers and volumes...$(RESET)"
	@$(COMPOSE) down -v --remove-orphans
	@echo "$(RED)Removing Inception images...$(RESET)"
	@docker image rm mariadb:inception wordpress:inception nginx:inception
	@echo "$(RED)Deleting persistent data directories...$(RESET)"
	@sudo rm -rf -- "$(DATA_PATH)/mariadb" "$(DATA_PATH)/wordpress"
	@echo "$(GREEN)Full Inception cleanup completed!$(RESET)"


# ==========================================
# HELP
# ==========================================

help:
	@echo ""
	@echo "$(GREEN)==========================================$(RESET)"
	@echo "$(GREEN)         42 INCEPTION - MAKEFILE          $(RESET)"
	@echo "$(GREEN)==========================================$(RESET)"
	@echo ""
	@echo "$(YELLOW)BUILD & DEPLOYMENT$(RESET)"
	@echo "  make             Build and start the project"
	@echo "  make up          Build and start all containers"
	@echo "  make prepare     Create data directories and check secrets"
	@echo "  make config      Validate Docker Compose configuration"
	@echo "  make build       Build all Docker images"
	@echo ""
	@echo "$(YELLOW)CONTAINER MANAGEMENT$(RESET)"
	@echo "  make start       Start existing containers"
	@echo "  make stop        Stop running containers"
	@echo "  make restart     Restart containers"
	@echo "  make down        Stop and remove containers and networks"
	@echo ""
	@echo "$(YELLOW)MONITORING$(RESET)"
	@echo "  make status      Show container status"
	@echo "  make logs        Follow logs from all services"
	@echo "  make logs SERVICE=nginx"
	@echo "                   Follow logs for a specific service"
	@echo "  make images      List Docker images"
	@echo ""
	@echo "$(YELLOW)CLEANUP$(RESET)"
	@echo "  make clean       Remove containers and networks"
	@echo "                   Preserve volumes and persistent data"
	@echo ""
	@echo "  make fclean CONFIRM=YES"
	@echo "$(RED)                   DANGER: Permanently delete containers,$(RESET)"
	@echo "$(RED)                   volumes, images and stored website data!$(RESET)"
	@echo ""
	@echo "$(GREEN)==========================================$(RESET)"
	@echo ""
