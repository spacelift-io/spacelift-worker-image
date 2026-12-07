terraform {
  required_version = ">= 1.6"

  # HashiCorp providers pinned exactly (INC-435): HashiCorp release credentials were
  # stolen on 2026-12-05. Only move to a newer release after checking its tag,
  # changelog and announcement. Versions are the newest released before that date.
  required_providers {
    spacelift = {
      source  = "spacelift-io/spacelift"
      version = "~> 1.0"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "= 6.75.0"
    }
    # Used only inside the workerpool module (autoscaler); pinned here because
    # root constraints apply to the whole module tree.
    external = {
      source  = "hashicorp/external"
      version = "= 2.4.2"
    }
    http = {
      source  = "hashicorp/http"
      version = "= 3.6.3"
    }
    null = {
      source  = "hashicorp/null"
      version = "= 3.3.2"
    }
  }
}

# In-Spacelift runs use the auto-injected SPACELIFT_API_TOKEN, so no explicit
# credentials are needed here. The stack's role must allow managing worker pools.
provider "spacelift" {}

# eu-west-1: the private AMI under test is a regional resource in its owner account.
provider "aws" {
  region = "eu-west-1"
}
