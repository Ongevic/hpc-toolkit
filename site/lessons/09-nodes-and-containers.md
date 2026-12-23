---
title: "Nodes and containers"
time: "15 min"
objectives:
  - See which nodes have free cores
  - Recognise a node where containers fail
  - Use container images without slowing down your jobs
---

# Nodes and containers

```bash
tk nodes            # free cores on each node, and the queue
tk nodes --best     # the node with the most free cores that can run containers
tk nodes --exclude  # the nodes to avoid in a container job
```

Free cores are only half the story. If jobs are waiting ahead of you, they may take them first. That is why `tk nodes` shows the queue under the table.

## The node that looks perfect and is not

Sometimes one node is empty and every container job on it fails with:

- exit code **127**
- an **empty** log

It looks like your script is broken. Often the node is: it cannot look up your user name, and Singularity needs that. Because its jobs die at once, the node stays empty, and Slurm keeps sending you there.

Check a node like this:

```bash
srun --nodelist=node05 --time=00:02:00 getent passwd "$(id -u)"
```

If it prints nothing, the lookup fails there. Add the node to `etc/nodes.conf`, with **tabs** between the three columns:

```text
node05	no	user lookup fails: exit 127, empty log
```

From now on `tk job` leaves that node out, and writes a comment above the line that says why. Tell your administrators too. When they have fixed it, remove the line: an old exclude list wastes good nodes.

## Working with images

A `.sif` file is one packed image. Some clusters unpack it again on every call, which is slow. Unpack it once instead, and use the folder:

```bash
singularity build --sandbox containers/dssat containers/dssat.sif
singularity exec containers/dssat ls /
```

Rules that save trouble:

- Keep the `.sif`. It is the original, and the folder can be made again.
- Keep one unpacked folder per model, and link to it from your projects.
- Never write results inside it. Connect your data folder instead:

```bash
singularity exec --bind "$PWD/data:/data" containers/dssat COMMAND
```

- Use the cluster's own `module load singularity`. A version you built yourself on the login node may not start on the compute nodes, because their system libraries can be older.

Next: [Check climate files](10-climate-files.md).
