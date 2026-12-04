TF ?= terraform

.PHONY: up down platform workloads fmt validate lint status

up: platform workloads ## Create the cluster, the platform services and the workloads

platform:
	$(TF) -chdir=platform init -input=false
	$(TF) -chdir=platform apply -input=false -auto-approve

workloads:
	$(TF) -chdir=workloads init -input=false
	$(TF) -chdir=workloads apply -input=false -auto-approve

down: ## Destroy everything, workloads first
	-$(TF) -chdir=workloads destroy -input=false -auto-approve
	$(TF) -chdir=platform destroy -input=false -auto-approve

fmt:
	$(TF) fmt -recursive

validate:
	$(TF) fmt -check -recursive
	$(TF) -chdir=platform init -backend=false -input=false >/dev/null
	$(TF) -chdir=platform validate
	$(TF) -chdir=workloads init -backend=false -input=false >/dev/null
	$(TF) -chdir=workloads validate

lint:
	tflint --init
	tflint --recursive

status:
	@$(TF) -chdir=platform output urls
	@echo "Grafana admin password: $$($(TF) -chdir=platform output -raw grafana_admin_password)"
	@echo "Argo CD admin password: $$(eval $$($(TF) -chdir=platform output -raw argocd_admin_password_command))"
