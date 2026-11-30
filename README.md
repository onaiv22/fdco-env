## Build Phases

1. VPC, subnets, IGW, NAT and route tables
2. EKS cluster IAM role
3. EKS control plane
4. EKS add-ons
5. Node IAM role
6. Managed node group
7. EKS Access Entries
8. VPC CNI Pod Identity
9. Prefix delegation
10. Deploy workloads
11. Service / ALB / Ingress


                   10.0.0.0/16
                       VPC
                        │
          ┌─────────────┴─────────────┐
       eu-west-2a                  eu-west-2b
          │                            │
   ┌──────┴──────┐              ┌──────┴──────┐
   │             │              │             │
Public         Private        Public         Private
10.0.0/24     10.0.4/22      10.0.1/24     10.0.8/22
   │             │              │             │
   └──── IGW     └──────┬───────┘             │
                        │                     │
                    NAT Gateway ◄─────────────┘
                        │
                       IGW


# EKS Terraform Lab

Terraform implementation of an Amazon EKS cluster built from scratch.

The purpose of this lab is to understand the individual AWS components
required to run EKS rather than relying on a pre-built Terraform module.

## Architecture

VPC: 10.0.0.0/16

### Public Subnets
- eu-west-2a: 10.0.0.0/24
- eu-west-2b: 10.0.1.0/24

### Private Subnets
- eu-west-2a: 10.0.4.0/22
- eu-west-2b: 10.0.8.0/22

Worker nodes are deployed into private subnets.

Private subnet outbound traffic:

Worker Node -> Private Route Table -> NAT Gateway -> Internet Gateway -> Internet


## EKS Control Plane

`aws_eks_cluster` creates the AWS-managed Kubernetes control plane.

AWS manages:
- API Server
- etcd
- Scheduler
- Controller Manager

The EKS control plane does not contain the worker nodes.


## EKS IAM Role

The EKS service assumes the cluster IAM role:

eks.amazonaws.com
        |
        | sts:AssumeRole
        v
EKS Cluster IAM Role
        |
        v
AmazonEKSClusterPolicy

The trust policy determines WHO can assume the role.

The permissions policy determines WHAT the role can do.


## EKS Networking

The EKS cluster uses the two private subnets.

AWS creates EKS networking interfaces (X-ENIs) in the VPC to allow
communication between the AWS-managed control plane and resources
inside the VPC.

Both endpoint types are enabled:

- Private endpoint: communication from within the VPC
- Public endpoint: allows kubectl/API access from outside the VPC


## Authentication

Authentication mode: EKS API

Modern EKS Access Entries are used instead of relying on the legacy
aws-auth ConfigMap.

Access direction:

IAM User/Role -> EKS Access Entry -> Kubernetes API


## EKS Add-ons

Add-ons are separate resources from the EKS control plane.

We will install:

- VPC CNI - Pod networking and VPC IP allocation
- CoreDNS - Kubernetes DNS
- kube-proxy - Kubernetes Service networking
- Metrics Server - CPU/memory metrics
- EKS Pod Identity Agent - allows Pods to assume IAM roles


## Pod Identity

Pod Identity is used when a Kubernetes workload needs access to AWS APIs.

Example:

aws-node Pod
     |
ServiceAccount: aws-node
     |
Pod Identity Association
     |
IAM Role
     |
AmazonEKS_CNI_Policy
     |
EC2 Networking APIs


## Access Entry vs Pod Identity

Access Entry:

IAM identity -> Kubernetes

Used when an IAM user/role/node needs access to the Kubernetes cluster.

Pod Identity:

Kubernetes Pod -> AWS

Used when a Kubernetes workload needs permission to call AWS APIs.


## VPC CNI Prefix Delegation

Without prefix delegation:

ENI -> individual secondary IPs -> Pods

With prefix delegation:

ENI -> /28 prefix -> Pod IPs

A /28 contains 16 IPv4 addresses.

Prefix delegation increases the IP capacity available to Pods without
requiring individual secondary IP allocation for every Pod.

Configuration:

ENABLE_PREFIX_DELEGATION=true
WARM_PREFIX_TARGET=1




## EKS Add-ons

EKS add-ons extend the functionality of the Kubernetes cluster.

### VPC CNI

Provides Kubernetes Pod networking.

The VPC CNI runs the `aws-node` DaemonSet on each worker node and
allocates VPC IP addresses to Pods.

Pod -> VPC IP -> AWS VPC

### CoreDNS

Provides DNS inside Kubernetes.

It allows workloads to communicate using Kubernetes DNS names rather
than IP addresses.

Example:

frontend -> backend.default.svc.cluster.local

### kube-proxy

Provides Kubernetes Service networking.

It maintains networking rules on each worker node so traffic sent to
a Kubernetes Service can reach the appropriate backend Pods.

### Metrics Server

Collects CPU and memory metrics from Kubernetes nodes and Pods.

Used by:

- `kubectl top`
- Horizontal Pod Autoscaler (HPA)

### EKS Pod Identity Agent

Runs on EKS worker nodes and allows Kubernetes workloads to obtain
temporary AWS IAM credentials using EKS Pod Identity.

Example:

Pod
 |
ServiceAccount
 |
Pod Identity Agent
 |
IAM Role
 |
AWS API

VPC CNI
→ Gives Pods VPC IP addresses
→ Runs aws-node DaemonSet

CoreDNS
→ Internal Kubernetes DNS
→ Allows service-name resolution

kube-proxy
→ Implements Kubernetes Service networking

Metrics Server
→ Provides CPU/memory metrics
→ Used by kubectl top and HPA

EKS Pod Identity Agent
→ Runs on nodes
→ Allows Pods to obtain IAM credentials through EKS Pod Identity

## EKS Managed Node Group

The EKS control plane does not run application workloads.

A Managed Node Group provides the EC2 worker nodes that make up the
Kubernetes data plane.

Architecture:

EKS Control Plane
       |
       | Kubernetes API
       |
Managed Node Group
       |
       +-- t3.small - private subnet AZ-a
       |
       +-- t3.small - private subnet AZ-b


### Node IAM Role

The EC2 worker nodes assume their own IAM role.

Trust relationship:

EC2
 |
 | sts:AssumeRole
 v
EKS Node IAM Role

Policies:

- AmazonEKSWorkerNodePolicy
  Allows the worker node to integrate with EKS.

- AmazonEC2ContainerRegistryPullOnly
  Allows the node to pull container images from Amazon ECR.

The VPC CNI policy is deliberately NOT attached to the node role.

The `aws-node` workload will receive its own IAM permissions using
EKS Pod Identity.


### Node Group Configuration

AMI:
Amazon Linux 2023 x86_64

Instance type:
t3.small

Capacity:
On-Demand

Disk:
20 GiB

Scaling:

Desired: 2
Minimum: 2
Maximum: 4

Worker nodes are deployed only into private subnets.

Outbound internet path:

Worker Node
    |
Private Subnet
    |
Private Route Table
    |
NAT Gateway
    |
Internet Gateway
    |
Internet

### VPC CNI

The Amazon VPC CNI provides Pod networking for EKS.

It runs the `aws-node` DaemonSet on every worker node and allows
Kubernetes Pods to receive IP addresses from the AWS VPC.

Architecture:

Pod
 |
 | VPC IP
 v
Worker Node ENI
 |
 v
AWS VPC


#### VPC CNI IAM Permissions

The `aws-node` workload needs permission to call AWS EC2 networking APIs
to manage ENIs, IP addresses and prefixes.

Instead of attaching `AmazonEKS_CNI_Policy` to every worker node,
EKS Pod Identity is used to give the `aws-node` workload its own
dedicated IAM role.

Architecture:

aws-node Pod
     |
     | uses
     v
ServiceAccount: aws-node
Namespace: kube-system
     |
     v
EKS Pod Identity Association
     |
     v
VPC CNI IAM Role
     |
     v
AmazonEKS_CNI_Policy
     |
     v
EC2 Networking APIs

This follows the principle of least privilege because the CNI
permissions are assigned specifically to the `aws-node` workload
rather than to every workload running on the EC2 worker nodes.


#### Prefix Delegation

Prefix delegation is enabled on the VPC CNI:

ENABLE_PREFIX_DELEGATION=true
WARM_PREFIX_TARGET=1

Without prefix delegation:

ENI
 |
 +-- Secondary IP
 +-- Secondary IP
 +-- Secondary IP
 |
 v
Pods

With prefix delegation:

ENI
 |
 +-- /28 IPv4 Prefix
 |      |
 |      +-- Pod IP
 |      +-- Pod IP
 |      +-- Pod IP
 |      +-- ...
 |
 v
Pods

A `/28` IPv4 prefix contains 16 IP addresses.

Instead of the VPC CNI requesting individual secondary IP addresses
from AWS, AWS delegates prefixes to the worker node ENIs. The CNI can
then allocate addresses from those prefixes to Pods.

`WARM_PREFIX_TARGET=1` tells the VPC CNI to keep one additional prefix
available so new Pods can receive IP addresses without waiting for
another prefix to be allocated.


#### Important: Prefix Delegation vs maxPods

Prefix delegation increases the number of Pod IP addresses that the
AWS networking layer can provide.

It does not automatically increase the Kubernetes kubelet `maxPods`
setting.

These are separate limits:

VPC CNI / Prefix Delegation
        |
        v
How many Pod IPs AWS networking can provide

kubelet maxPods
        |
        v
How many Pods Kubernetes allows on the node

Therefore, both networking capacity and the node's `maxPods`
configuration must be considered when determining actual Pod density.

## VPC CNI Prefix Delegation and maxPods

The Amazon VPC CNI assigns VPC IP addresses to Kubernetes Pods.

By default, the VPC CNI assigns individual secondary IP addresses to
the worker node ENIs.

With Prefix Delegation enabled, AWS assigns IPv4 prefixes to the ENIs
instead.

Terraform configuration:

```hcl
configuration_values = jsonencode({
  env = {
    ENABLE_PREFIX_DELEGATION = "true"
    WARM_PREFIX_TARGET        = "1"
  }
})
```

The networking model becomes:

```text
Worker Node
    |
    v
   ENI
    |
    +---- /28 Prefix
    |        |
    |        +-- Pod IP
    |        +-- Pod IP
    |        +-- Pod IP
    |        +-- ...
    |
    +---- Additional /28 Prefixes as required
```

A `/28` contains 16 IPv4 addresses.

Prefix Delegation therefore allows the VPC CNI to allocate Pod IP
addresses from prefixes rather than requesting individual secondary
IP addresses from AWS.

`WARM_PREFIX_TARGET=1` tells the VPC CNI to maintain one additional
prefix of available IP capacity for new Pods.


### Prefix Delegation vs maxPods

Enabling Prefix Delegation increases the IP capacity available to the
worker node, but it does not by itself determine how many Pods
Kubernetes will schedule onto that node.

There are two separate limits:

```text
AWS Networking
-------------------------
ENI
 |
 +-- /28
 +-- /28
 +-- /28
 |
 v
Available Pod IP capacity


Kubernetes
-------------------------
kubelet
 |
 v
maxPods
 |
 v
Maximum Pods Kubernetes
will schedule on the node
```

Therefore:

```text
Actual Pod capacity
        =
the lower practical limit of
(Networking IP capacity, kubelet maxPods)
```

For example, a node could have enough VPC CNI networking capacity for
many Pods but still report:

```text
maxPods = 11
```

Kubernetes would still limit that node to its configured Pod capacity.


### Checking maxPods

The following command shows the Pod capacity reported by each
Kubernetes worker node:

```bash
kubectl get nodes \
  -o custom-columns=NAME:.metadata.name,MAX-PODS:.status.capacity.pods
```

The custom columns read:

- `NAME:.metadata.name` - Kubernetes node name
- `MAX-PODS:.status.capacity.pods` - Pod capacity reported by the node

Example:

```text
NAME                                         MAX-PODS
ip-10-0-4-125.eu-west-2.compute.internal     50
ip-10-0-9-227.eu-west-2.compute.internal     50
```

This command should be checked after enabling Prefix Delegation to
confirm that the Kubernetes node's Pod capacity is configured to take
advantage of the additional networking capacity.

In this lab, Prefix Delegation controls the AWS networking/IP side,
while the kubelet `maxPods` configuration controls the Kubernetes
scheduling side.

## EKS Pod Identity

Some Kubernetes workloads need permission to call AWS APIs.

In this cluster, the VPC CNI is one example. The VPC CNI runs the
`aws-node` DaemonSet, which creates an `aws-node` Pod on every worker
node.

Each `aws-node` Pod runs using the Kubernetes ServiceAccount:

```text
Namespace:       kube-system
ServiceAccount:  aws-node
```

The `aws-node` workload needs AWS permissions to manage networking
resources such as ENIs, IP addresses and prefixes.

Instead of giving these permissions to the EC2 worker node IAM role,
EKS Pod Identity is used to give the workload its own IAM role.

```text
VPC CNI Add-on
      |
      v
aws-node DaemonSet
      |
      v
aws-node Pod (one per worker node)
      |
      v
ServiceAccount: aws-node
Namespace: kube-system
      |
      v
EKS Pod Identity Association
      |
      v
VPC CNI IAM Role
      |
      v
AmazonEKS_CNI_Policy
      |
      v
AWS EC2 Networking APIs
```

### Pod Identity Components

**ServiceAccount**

The Kubernetes identity used by the workload.

In this case:

```text
kube-system/aws-node
```

**Pod Identity Association**

Maps a specific ServiceAccount in a specific namespace to an IAM role:

```text
Cluster + Namespace + ServiceAccount -> IAM Role
```

This means other Pods in `kube-system` do not automatically receive
the same AWS permissions.

**IAM Role**

The AWS identity that the workload is allowed to use.

**IAM Policy**

Defines what the workload can do in AWS.

For the VPC CNI:

```text
IAM Role
   |
   v
AmazonEKS_CNI_Policy
```

**EKS Pod Identity Agent**

Runs on the worker nodes and enables Pods using EKS Pod Identity to
obtain temporary AWS credentials.

The agent itself is not mapped to the VPC CNI IAM role. The Pod
Identity Association maps the `aws-node` ServiceAccount to the role.


### Pod Identity vs IRSA

IRSA is the older, widely used EKS approach:

```text
Pod
 |
ServiceAccount
 |
OIDC
 |
IRSA
 |
IAM Role
```

EKS Pod Identity is the newer EKS-native approach:

```text
Pod
 |
ServiceAccount
 |
EKS Pod Identity
 |
IAM Role
```

Both solve the same fundamental problem:

> Allow a specific Kubernetes workload to access AWS without giving
> AWS permissions to every Pod running on the worker node.


### Access Direction

It is important not to confuse workload access with cluster access.

```text
IAM User / IAM Role
        |
        v
EKS Access Entry
        |
        v
Kubernetes

Used for:
AWS identity -> EKS/Kubernetes access
```

Whereas:

```text
Kubernetes Pod
        |
        v
EKS Pod Identity
        |
        v
IAM Role
        |
        v
AWS

Used for:
Kubernetes workload -> AWS access
```

## EBS CSI Persistent Storage

The Amazon EBS CSI Driver allows Kubernetes workloads running on EKS
to dynamically provision and mount Amazon EBS volumes.

The driver contains two main components:

```text
EBS CSI Driver
 |
 +-- Controller - Deployment
 |      |
 |      +-- Creates EBS volumes
 |      +-- Deletes EBS volumes
 |      +-- Coordinates attach/detach operations
 |
 +-- Node - DaemonSet
        |
        +-- Runs on worker nodes
        +-- Handles node-level volume operations
        +-- Mounts storage for Pods
```

The EBS CSI controller requires access to AWS APIs.

EKS Pod Identity provides these permissions:

```text
ebs-csi-controller
        |
ServiceAccount:
ebs-csi-controller-sa
        |
EKS Pod Identity Association
        |
EBS CSI IAM Role
        |
AmazonEBSCSIDriverPolicy
        |
AWS EBS APIs
```

This keeps EBS permissions separate from the EC2 worker node IAM role.

### Dynamic Provisioning

A StorageClass defines how Kubernetes should provision storage.

The `gp3` StorageClass uses:

```text
provisioner: ebs.csi.aws.com
volumeBindingMode: WaitForFirstConsumer
```

An application can then request storage using a PersistentVolumeClaim:

```text
Pod
 |
PVC
 |  requests 10Gi
 v
gp3 StorageClass
 |
 v
EBS CSI Driver
 |
 v
AWS EBS Volume
 |
 v
PersistentVolume
 |
 v
Mounted into Pod
```

With dynamic provisioning, EBS volumes and PersistentVolumes do not
need to be created manually.

`WaitForFirstConsumer` delays EBS provisioning until Kubernetes knows
where the consuming Pod will be scheduled. This allows the EBS volume
to be created in the appropriate Availability Zone.
