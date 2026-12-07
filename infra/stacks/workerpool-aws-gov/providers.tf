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

provider "spacelift" {}


# The standard Spacelift AWS cloud integration assumes a role FROM Spacelift's
# commercial account; cross-partition sts:AssumeRole is unsupported,
# so it cannot reach GovCloud.
# Uses Spacelift OIDC federation (no long-lived keys).
provider "aws" {
  region = "us-gov-west-1"

  assume_role_with_web_identity {
    role_arn                = var.gov_deployer_role_arn
    web_identity_token_file = "/mnt/workspace/spacelift.oidc"
    session_name            = "spacelift-ami-gov-testpool"
  }
}
