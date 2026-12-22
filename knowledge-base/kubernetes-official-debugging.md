# Kubernetes Official Documentation — Debugging Pods & Applications

Source: kubernetes.io (Kubernetes docs, current as of Dec 2026). Canonical reference for pod investigation.



---

## Source page: Troubleshoot Applications (overview)
URL: https://kubernetes.io/docs/tasks/debug/debug-application/

## Troubleshooting Applications
Debugging common containerized application issues.

This doc contains a set of resources for fixing issues with containerized applications. It covers things like common issues with Kubernetes resources (like Pods, Services, or StatefulSets), advice on making sense of container termination messages, and ways to debug running containers.

###### Debug Pods


---

## Source page: Debug Pods
URL: https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/

## Debug Pods

This guide is to help users debug applications that are deployed into Kubernetes
and not behaving correctly. This is not a guide for people who want to debug their cluster.
For that you should check out this guide.

### Diagnosing the problem

The first step in troubleshooting is triage. What is the problem?
Is it your Pods, your Replication Controller or your Service?
- Debugging Pods
- Debugging Replication Controllers
- Debugging Services

#### Debugging Pods

The first step in debugging a Pod is taking a look at it. Check the current
state of the Pod and recent events with the following command:
```
kubectl describe pods ${POD_NAME}

```

Look at the state of the containers in the pod. Are they all Running?
Have there been recent restarts?

Continue debugging depending on the state of the pods.

##### My pod stays pending

If a Pod is stuck in Pending it means that it can not be scheduled onto a node.
Generally this is because there are insufficient resources of one type or another
that prevent scheduling. Look at the output of the kubectl describe ... command above.
There should be messages from the scheduler about why it can not schedule your pod.
Reasons include:
- 

You don't have enough resources: You may have exhausted the supply of CPU
or Memory in your cluster, in this case you need to delete Pods, adjust resource
requests, or add new nodes to your cluster. See Compute Resources document
for more information.
- 

You are using hostPort: When you bind a Pod to a hostPort there are a
limited number of places that pod can be scheduled. In most cases, hostPort
is unnecessary, try using a Service object to expose your Pod. If you do require
hostPort then you can only schedule as many Pods as there are nodes in your Kubernetes cluster.

##### My pod stays waiting

If a Pod is stuck in the Waiting state, then it has been scheduled to a worker node,
but it can't run on that machine. Again, the information from kubectl describe ...
should be informative. The most common cause of Waiting pods is a failure to pull the image.
There are three things to check:
- Make sure that you have the name of the image correct.
- Have you pushed the image to the registry?
- Try to manually pull the image to see if the image can be pulled. For example,
if you use Docker on your PC, run docker pull <image>.

##### My pod stays terminating

If a Pod is stuck in the Terminating state, it means that a deletion has been
issued for the Pod, but the control plane is unable to delete the Pod object.

This typically happens if the Pod has a finalizer
and there is an admission webhook
installed in the cluster that prevents the control plane from removing the
finalizer.

To identify this scenario, check if your cluster has any
ValidatingWebhookConfiguration or MutatingWebhookConfiguration that target
UPDATE operations for pods resources.

If the webhook is provided by a third-party:
- Make sure you are using the latest version.
- Disable the webhook for UPDATE operations.
- Report an issue with the corresponding provider.

If you are the author of the webhook:
- For a mutating webhook, make sure it never changes immutable fields on
UPDATE operations. For example, changes to containers are usually not allowed.
- For a validating webhook, make sure that your validation policies only apply
to new changes. In other words, you should allow Pods with existing violations
to pass validation. This allows Pods that were created before the validating
webhook was installed to continue running.

##### My pod is crashing or otherwise unhealthy

Once your pod has been scheduled, the methods described in
Debug Running Pods
are available for debugging.

##### My pod is running but not doing what I told it to do

If your pod is not behaving as you expected, it may be that there was an error in your
pod description (e.g. mypod.yaml file on your local machine), and that the error
was silently ignored when you created the pod. Often a section of the pod description
is nested incorrectly, or a key name is typed incorrectly, and so the key is ignored.
For example, if you misspelled command as commnd then the pod will be created but
will not use the command line you intended it to use.

The first thing to do is to delete your pod and try creating it again with the --validate option.
For example, run kubectl apply --validate -f mypod.yaml.
If you misspelled command as commnd then will give an error like this:
```
I0805 10:43:25.129850 46757 schema.go:126] unknown field: commnd
I0805 10:43:25.129973 46757 schema.go:129] this may be a false alarm, see https://github.com/kubernetes/kubernetes/issues/6842
pods/mypod

```


---

## Source page: Determine the Reason for Pod Failure
URL: https://kubernetes.io/docs/tasks/debug/debug-application/determine-reason-pod-failure/

## Determine the Reason for Pod Failure

This page shows how to write and read a Container termination message.

Termination messages provide a way for containers to write
information about fatal events to a location where it can
be easily retrieved and surfaced by tools like dashboards
and monitoring software. In most cases, information that you
put in a termination message should also be written to
the general
Kubernetes logs.

### Before you begin

You need to have a Kubernetes cluster, and the kubectl command-line tool must
be configured to communicate with your cluster. It is recommended to run this tutorial on a cluster with at least two nodes that are not acting as control plane hosts. If you do not already have a
cluster, you can create one by using
minikube
or you can use one of these Kubernetes playgrounds:
- iximiuz Labs
- Killercoda
- KodeKloud

### Writing and reading a termination message

In this exercise, you create a Pod that runs one container.
The manifest for that Pod specifies a command that runs when the container starts:debug/termination.yaml

```
apiVersion: v1
kind: Pod
metadata:
name: termination-demo
spec:
containers:
- name: termination-demo-container
image: debian
command: ["/bin/sh"]
args: ["-c", "sleep 10 && echo Sleep expired > /dev/termination-log"]

```


---

## Source page: Debug Running Pods
URL: https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/

## Debug Running Pods

This page explains how to debug Pods running (or crashing) on a Node.

### Before you begin

- Your Pod should already be
scheduled and running. If your Pod is not yet running, start with Debugging
Pods.
- For some of the advanced debugging steps you need to know on which Node the
Pod is running and have shell access to run commands on that Node. You don't
need that access to run the standard debug steps that use kubectl.

### Using kubectl describe pod to fetch details about pods

For this example we'll use a Deployment to create two pods, similar to the earlier example.application/nginx-with-request.yaml

```
apiVersion: apps/v1
kind: Deployment
metadata:
name: nginx-deployment
spec:
selector:
matchLabels:
app: nginx
replicas: 2
template:
metadata:
labels:
app: nginx
spec:
containers:
- name: nginx
image: nginx
resources:
limits:
memory: "128Mi"
cpu: "500m"
ports:
- containerPort: 80

```


---

## Source page: Get a Shell to a Running Container
URL: https://kubernetes.io/docs/tasks/debug/debug-application/get-shell-running-container/

## Get a Shell to a Running Container

This page shows how to use kubectl exec to get a shell to a
running container.

### Before you begin

You need to have a Kubernetes cluster, and the kubectl command-line tool must
be configured to communicate with your cluster. It is recommended to run this tutorial on a cluster with at least two nodes that are not acting as control plane hosts. If you do not already have a
cluster, you can create one by using
minikube
or you can use one of these Kubernetes playgrounds:
- iximiuz Labs
- Killercoda
- KodeKloud

### Getting a shell to a container

In this exercise, you create a Pod that has one container. The container
runs the nginx image. Here is the configuration file for the Pod:application/shell-demo.yaml

```
apiVersion: v1
kind: Pod
metadata:
name: shell-demo
spec:
volumes:
- name: shared-data
emptyDir: {}
containers:
- name: nginx
image: nginx
volumeMounts:
- name: shared-data
mountPath: /usr/share/nginx/html
hostNetwork: true
dnsPolicy: Default

```


---

## Source page: Debug Init Containers
URL: https://kubernetes.io/docs/tasks/debug/debug-application/debug-init-containers/

## Debug Init Containers

This page shows how to investigate problems related to the execution of
Init Containers. The example command lines below refer to the Pod as
<pod-name> and the Init Containers as <init-container-1> and
<init-container-2>.

### Before you begin

You need to have a Kubernetes cluster, and the kubectl command-line tool must
be configured to communicate with your cluster. It is recommended to run this tutorial on a cluster with at least two nodes that are not acting as control plane hosts. If you do not already have a
cluster, you can create one by using
minikube
or you can use one of these Kubernetes playgrounds:
- iximiuz Labs
- Killercoda
- KodeKloud

To check the version, enter kubectl version.
- You should be familiar with the basics of
Init Containers.
- You should have Configured an Init Container.

### Checking the status of Init Containers

Display the status of your pod:
```
kubectl get pod <pod-name>

```

For example, a status of Init:1/2 indicates that one of two Init Containers
has completed successfully:
```
NAME READY STATUS RESTARTS AGE
<pod-name> 0/1 Init:1/2 0 7s

```

See Understanding Pod status for more examples of
status values and their meanings.

### Getting details about Init Containers

View more detailed information about Init Container execution:
```
kubectl describe pod <pod-name>

```


---

## Source page: Debug Services
URL: https://kubernetes.io/docs/tasks/debug/debug-application/debug-service/

## Debug Services

An issue that comes up rather frequently for new installations of Kubernetes is
that a Service is not working properly. You've run your Pods through a
Deployment (or other workload controller) and created a Service, but you
get no response when you try to access it. This document will hopefully help
you to figure out what's going wrong.

### Running commands in a Pod

For many steps here you will want to see what a Pod running in the cluster
sees. The simplest way to do this is to run an interactive busybox Pod:
```
kubectl run -it --rm --restart=Never busybox --image=registry.k8s.io/busybox:1.27.2 sh

```

##### Note:
If you don't see a command prompt, try pressing enter.

If you already have a running Pod that you prefer to use, you can run a
command in it using:
```
kubectl exec <POD-NAME> -c <CONTAINER-NAME> -- <COMMAND>

```


---

## Source page: Debug a StatefulSet
URL: https://kubernetes.io/docs/tasks/debug/debug-application/debug-statefulset/

## Debug a StatefulSet

This task shows you how to debug a StatefulSet.

### Before you begin

- You need to have a Kubernetes cluster, and the kubectl command-line tool must be configured to communicate with your cluster.
- You should have a StatefulSet running that you want to investigate.

### Debugging a StatefulSet

In order to list all the pods which belong to a StatefulSet, which have a label app.kubernetes.io/name=MyApp set on them,
you can use the following:
```
kubectl get pods -l app.kubernetes.io/name=MyApp

```

If you find that any Pods listed are in Unknown or Terminating state for an extended period of time,
refer to the Deleting StatefulSet Pods task for
instructions on how to deal with them.
You can debug individual Pods in a StatefulSet using the
Debugging Pods guide.

### What's next

Learn more about debugging an init-container.

### Feedback

Was this page helpful?Yes
No

Thanks for the feedback. If you have a specific, answerable question about how to use Kubernetes, ask it on
Stack Overflow.
Open an issue in the GitHub Repository if you want to
report a problem
or
suggest an improvement.