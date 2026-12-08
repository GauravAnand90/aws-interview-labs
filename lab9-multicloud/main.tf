terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.0"
    }
    google = {
      source  = "hashicorp/google"
      version = ">= 6.0"
    }
    oci = {
      source = "oracle/oci"
    }
  }
}

variable "gcp_project" {
  type    = string
  default = "my-gcp-project"
}

variable "oci_compartment_id" {
  type    = string
  default = "ocid1.compartment.oc1..example"
}

provider "azurerm" {
  features {}
}

provider "google" {
  project = var.gcp_project
  region  = "us-west1"
}

provider "oci" {
  region = "us-sanjose-1"
}

resource "azurerm_resource_group" "net" {
  name     = "rg-lab9-network"
  location = "westus2"
}

resource "azurerm_virtual_network" "hub" {
  name                = "vnet-hub"
  address_space       = ["10.70.0.0/16"]
  location            = azurerm_resource_group.net.location
  resource_group_name = azurerm_resource_group.net.name
}

resource "azurerm_subnet" "app" {
  name                 = "snet-app"
  resource_group_name  = azurerm_resource_group.net.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = ["10.70.1.0/24"]
}

resource "azurerm_network_security_group" "app" {
  name                = "nsg-app"
  location            = azurerm_resource_group.net.location
  resource_group_name = azurerm_resource_group.net.name

  security_rule {
    name                       = "allow-https-internal"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "10.0.0.0/8"
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "app" {
  subnet_id                 = azurerm_subnet.app.id
  network_security_group_id = azurerm_network_security_group.app.id
}

resource "google_compute_network" "vpc" {
  name                    = "vpc-lab9"
  auto_create_subnetworks = false
  routing_mode            = "GLOBAL"
}

resource "google_compute_subnetwork" "app" {
  name          = "snet-app"
  ip_cidr_range = "10.80.1.0/24"
  region        = "us-west1"
  network       = google_compute_network.vpc.id
}

resource "google_compute_router" "router" {
  name    = "cr-lab9"
  region  = "us-west1"
  network = google_compute_network.vpc.id
  bgp {
    asn = 64514
  }
}

resource "google_compute_firewall" "allow_https_internal" {
  name          = "allow-https-internal"
  network       = google_compute_network.vpc.name
  source_ranges = ["10.0.0.0/8"]
  allow {
    protocol = "tcp"
    ports    = ["443"]
  }
}

resource "oci_core_vcn" "vcn" {
  compartment_id = var.oci_compartment_id
  cidr_blocks    = ["10.90.0.0/16"]
  display_name   = "vcn-lab9"
}

resource "oci_core_subnet" "app" {
  compartment_id = var.oci_compartment_id
  vcn_id         = oci_core_vcn.vcn.id
  cidr_block     = "10.90.1.0/24"
  display_name   = "snet-app"
}

resource "oci_core_drg" "drg" {
  compartment_id = var.oci_compartment_id
  display_name   = "drg-lab9"
}

resource "oci_core_drg_attachment" "vcn" {
  drg_id = oci_core_drg.drg.id
  network_details {
    id   = oci_core_vcn.vcn.id
    type = "VCN"
  }
}
