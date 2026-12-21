terraform {
  backend "azurerm" {
    resource_group_name  = "CAPGEMINI-INTERVIEW"
    storage_account_name = "sttfexam1505526825"
    container_name       = "tfstate"
    key                  = "exam-results.tfstate"
    use_azuread_auth     = true
  }
}
