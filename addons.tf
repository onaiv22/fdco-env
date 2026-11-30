# VPC CNI
# Provides Pod networking and assigns VPC IP addresses to Pods.
# Runs the aws-node DaemonSet on each worker node.
# Uses EKS Pod Identity for AWS networking permissions.
# Prefix delegation assigns /28 prefixes to ENIs for increased Pod IP capacity.
resource "aws_eks_addon" "vpc_cni" {
  cluster_name = aws_eks_cluster.main.name
  addon_name   = "vpc-cni"

  configuration_values = jsonencode({
    env = {
      ENABLE_PREFIX_DELEGATION = "true"
      WARM_PREFIX_TARGET       = "1"
    }
  })
}

# CoreDNS
# Provides internal DNS resolution inside Kubernetes.
resource "aws_eks_addon" "coredns" {
  cluster_name = aws_eks_cluster.main.name
  addon_name   = "coredns"

  depends_on = [
    aws_eks_node_group.main
  ]
}

# kube-proxy
# Implements Kubernetes Service networking on worker nodes.
resource "aws_eks_addon" "kube_proxy" {
  cluster_name = aws_eks_cluster.main.name
  addon_name   = "kube-proxy"
}

# Metrics Server
# Provides CPU/memory metrics used by kubectl top and HPA.
resource "aws_eks_addon" "metrics_server" {
  cluster_name = aws_eks_cluster.main.name
  addon_name   = "metrics-server"

  depends_on = [
    aws_eks_node_group.main
  ]
}

# EKS Pod Identity Agent
# Allows Pods to obtain AWS IAM credentials using EKS Pod Identity.
resource "aws_eks_addon" "pod_identity_agent" {
  cluster_name = aws_eks_cluster.main.name
  addon_name   = "eks-pod-identity-agent"
}

# EBS CSI Driver
# Provides persistent EBS storage for Kubernetes workloads.
# The controller manages the EBS volume lifecycle.
# The node component runs as a DaemonSet and mounts volumes on worker nodes.
resource "aws_eks_addon" "ebs_csi" {
  cluster_name = aws_eks_cluster.main.name
  addon_name   = "aws-ebs-csi-driver"

  depends_on = [
    aws_eks_node_group.main,
    aws_eks_pod_identity_association.ebs_csi
  ]
}