# ============================================================
# IRSA - IAM Roles for Service Accounts
# ============================================================

# TLS certificate used to obtain the thumbprint for the
# EKS OIDC issuer.
data "tls_certificate" "eks" {
  url = aws_eks_cluster.main.identity[0].oidc[0].issuer
}

# Register the EKS cluster's OIDC issuer with AWS IAM.
# This allows IAM to trust Kubernetes ServiceAccount tokens
# issued by this EKS cluster.
resource "aws_iam_openid_connect_provider" "eks" {
  url = aws_eks_cluster.main.identity[0].oidc[0].issuer

  client_id_list = [
    "sts.amazonaws.com"
  ]

  thumbprint_list = [
    data.tls_certificate.eks.certificates[0].sha1_fingerprint
  ]
}

locals {
  oidc_provider = replace(
    aws_eks_cluster.main.identity[0].oidc[0].issuer,
    "https://",
    ""
  )
}