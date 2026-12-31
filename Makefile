.PHONY: help check lint lint-stylua lint-selene format

help:
	@echo "Usage: make <target>"
	@echo ""
	@echo "  check        run stylua and selene checks"
	@echo "  lint-stylua  check formatting with stylua"
	@echo "  lint-selene  lint with selene"
	@echo "  format       format with stylua"

check: lint

lint: lint-stylua lint-selene

lint-stylua:
	stylua --check lua plugin

lint-selene:
	selene lua plugin

format:
	stylua lua plugin
