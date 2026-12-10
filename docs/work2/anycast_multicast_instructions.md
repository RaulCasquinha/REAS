# Application and Services Delivery Networks — Anycast and Multicast

*Author: Nuno Cruz — V2.03 (converted from `2-Anycast Multicast.pdf`)*

---

## Anycast

Anycast is a network addressing method where the same IP address is assigned to multiple
interfaces, usually across different locations. Routers direct traffic for the anycast IP to the
topologically closest host based on routing metrics.

This provides improved performance as clients access the nearby host rather than one physically
farther away. Anycast can also enhance redundancy and availability. If one interface goes down,
traffic is automatically routed to another available one.

In this lab, we will deploy an anycast service using Containerlab to simulate a network topology
on a single host. Arista cEOS will provide routing between the containers.

We will configure OSPF to advertise the same loopback address from multiple Arista routers. A
server container will also be assigned this address.

Testing connectivity from different points in the topology will demonstrate the routing to the
closest router interface.

We will also explore service monitoring and routing failover when the server is unavailable. This
demonstrates how anycast provides resilience against failures.

By the end of the lab, you will gain practical experience setting up and testing an anycast
architecture using routing protocols like OSPF. This is a useful technique for improving
performance and reliability of services across distributed infrastructure.

### Figure 1: Anycast network diagram

The topology (see `2-Anycast Multicast.pdf`, page 2) consists of:

- **Router 1** (lo0: `172.16.0.1/32`) connecting to:
  - `ISP#1` DNS Server #1 (`192.168.101.0/24`) via `eth4`
  - Client (`192.168.103.0/24`, `ISP#3`) via `eth2`
  - Lab Network (DHCP + NAT) via `eth3`
  - Router 2 via `eth1` over `172.16.12.0/24`
- **Router 2** (lo0: `172.16.0.2/32`) connecting to:
  - `ISP#2` DNS Server #2 (`192.168.102.0/24`) via `eth2`
  - Router 1 via `eth1` over `172.16.12.0/24`

On both DNS servers you will need to add an additional virtual interface with the same selected
anycast address, for example `10.255.255.255`.

### Simulating the network with Containerlab

The topology is complex enough that we resort to containers, using [Containerlab](https://containerlab.dev),
a tool that automates the effort of connecting virtual networks to virtual devices.

Install Containerlab by adding the source and installing the package:

```bash
$ bash -c "$(wget -qO - https://get.containerlab.dev)"
```

After installation we need to add the Container Images from our devices to Docker. We will need
images from Arista. Arista requires you to register on their website to download the Arista cEOS
image from [here](https://www.arista.com/en/support/software-download). The image is also
available at Moodle.

After downloading the latest image for 64-bit, you can import it:

```bash
$ docker import cEOS64-lab-4.30.2F.tar.xz ceos:4.30.2F
```

Adjust the version to the correct one. Next, tag this version as the latest one:

```bash
$ docker tag ceos:4.30.2F ceos:latest
```

This concludes the Arista cEOS container installation.

### Topology definition

The network topology is defined with a YAML file:

```yaml
name: anycast

topology:
  kinds:
    linux:
      image: wbitt/network-multitool:extra
    ceos:
      image: ceos
  nodes:
    r1:
      kind: ceos
    r2:
      kind: ceos
    dns1:
      kind: ceos
    dns2:
      kind: ceos
    client:
      kind: linux

  links:
    - endpoints: ["r1:eth1", "r2:eth1"]
    - endpoints: ["r1:eth2", "client:eth1"]
    - endpoints: ["r1:eth3", "macvlan:enp1s0"]
    - endpoints: ["r1:eth4", "dns1:eth1"]
    - endpoints: ["r2:eth2", "dns2:eth1"]
```

You can follow the tutorial on the [Containerlab site](https://containerlab.dev/quickstart/) for
details.

Notice that the routers and DNS servers will all be using the Arista image, so you need to
configure all devices using the Arista CLI. In order to enable the DNS forwarding service on
Arista devices you may follow the
[guide available here](https://arista.my.site.com/AristaCommunity/s/article/configure-and-troubleshoot-dns-on-eos).

You should run OSPF between devices to propagate the anycast route. Do not run OSPF on the
interface that's connected to the Lab network. To test that the anycast service is working you may
turn the best server off to force the client to use the next one.

### What to include on the report?

- Network diagram showing routers, interfaces, servers, clients;
- Configuration snippets for OSPF, assigning anycast addresses;
- Output of show commands verifying:
  - OSPF neighbours;
  - Loopback interfaces;
  - Anycast IP address configured;
  - IP addresses assigned to routers, server, clients.
- Results of testing connectivity to anycast IP from different clients;
- Traceroute output demonstrating routing to topologically closest router;
- Metrics collected like latency, packet loss, for each client;
- Process of service monitoring and routing failover when server goes down;
- OSPF routing changes and verification of traffic shift to alternate router;
- Analysis of benefits provided by Anycast compared to unicast addressing;
- Scalability considerations when adding more anycast nodes;
- Discussion of other possible use cases for Anycast;

The report should demonstrate an understanding of how Anycast routing functions based on
topology and metrics. It should characterize the failover behaviour in case of node failures. It
should also analyse the advantages of Anycast over standard unicast addressing for services.

---

## IP Multicast Intra-Domain

You will now gain hands-on experience with IP multicast by setting up a PIM-SM topology with
Containerlab.

Start by defining a custom Containerlab topology YAML file with the following Figure 2 as
reference.

### Figure 2: Multicast network architecture

The topology (see `2-Anycast Multicast.pdf`, page 4) consists of:

- **Router 1** (lo0: `172.16.0.1/32`):
  - Client Network (`192.168.1.0/24`) via `eth2`
  - Router 2 via `eth1` over `172.16.12.0/24`
  - Router 3 via `eth3` over `172.16.13.0/24`
- **Router 2** (lo0: `172.16.0.2/32`):
  - Source Network, Multicast Source (`192.168.2.0/24`) via `eth2`
  - Router 1 via `eth1` over `172.16.12.0/24`
  - Router 3 via `eth3` over `172.16.23.0/24`
- **Router 3** (lo0: `172.16.0.3/32`):
  - Router 1 via `eth1` over `172.16.13.0/24`
  - Router 2 via `eth2` over `172.16.23.0/24`
  - Lab Network (DHCP + NAT) via `eth3`

Next, configure PIM sparse mode on the router interfaces. Select **Router 3** to operate as the RP.
Arista documentation is available
[here](https://www.arista.com/en/um-eos/eos-protocol-independent-multicast).

Verify PIM neighbour adjacencies are established between the routers.

Pick one server to be a multicast source. Configure IGMP join on another server to receive the
group. You can use IPerf to perform the IGMP joins and to assess if IP Multicast is working
correctly. IPerf 3 has some issues with IP multicast, if you need to add IPerf 2, you can add it to
the image:

```bash
$ docker exec -it clab-multicast-client apk add iperf
$ docker exec -it clab-multicast-server apk add iperf
```

Observe the PIM messages exchanged as the multicast tree is built. Note which interfaces are
added to the outgoing interface list.

Once the multicast stream is flowing, experiment with bringing links or routers up/down. Watch
the protocol reconverge.

If the First Hop Router isn't routing multicast packets, and the multicast routing table is empty
you may need to change the way Arista does IP multicast forwarding by using the following
configuration:

```
router multicast
   ipv4
      routing
      software-forwarding sfe
```

By last, try enabling RP redundancy by configuring Anycast RP. Test failover when the active RP
goes offline.

Finally, add additional multicast sources, receivers and groups. Analyse the shared and
source-specific trees created.

The key learning objectives are to:

- Gain proficiency with PIM-SM operations and troubleshooting;
- Understand construction of multicast delivery trees;
- Recognize benefits and trade-offs of shared vs source trees;
- Leverage Containerlab to quickly test different scenarios by modifying the topology or
  router configurations.

### What to include on the report?

- Network diagram of the PIM-SM topology showing routers, links, sources, receivers;
- Configuration snippets enabling PIM-SM and IGMP on routers and hosts;
- Output of show commands verifying:
  - PIM neighbours;
  - RP mapping;
  - Multicast routing table entries;
  - Joined multicast groups.
- Timeline diagram illustrating PIM protocol messaging as new sources/receivers come online;
- Details of PIM state changes on relevant interfaces/routers;
- Growth of the multicast delivery tree as more sources activate;
- Performance metrics - latency, throughput, packet loss;
- Observation of failover process and routing changes when links or routers fail;
- Analysis of shared vs source-specific delivery trees;
- Recommendations for optimization - RP placement, DR priorities, interface throughput;
- Discussion of PIM-SSM for one-to-many streaming;

The report should demonstrate understanding of PIM-SM protocol mechanics like join/prune
messaging. It should characterize the construction of multicast trees and routing changes during
events like link failures. It should also highlight design best practices for reliable multicast
delivery.

---

## IP Multicast Inter-Domain

In this lab, you will interconnect two PIM-SM domains and configure Anycast RPs for inter-domain
multicast.

1. Define a new Containerlab topology representing adding a new different network to the
   previous one.
2. Within each network, configure PIM-SM with routers operating as candidate RPs.
3. Pick one router in each domain to also be configured as an Anycast RP, by assigning it a
   dedicated loopback interface.
4. Enable MSDP peering between the domains to exchange active multicast sources.
5. Advertise the Anycast RP loopbacks externally through BGP/OSPF (or any other protocol
   of your choice).
6. Start a multicast stream in one domain and configure an IGMP join in the other domain.
7. Analyze the MSDP and BGP routing to enable end-to-end connectivity.
8. Bring down the active RPs and observe failover to the backup via Anycast.
9. Add additional source streams and monitor the (S,G) states populated.

Key learning objectives:

- Understand MSDP and Anycast RP for inter-domain multicast;
- Analyze flow of SA messages for source discovery;
- Recognize benefits of Anycast RP redundancy;
- Diagnose failover when RPs go down.

This exercise helps cement inter-domain interactions and configuration for multicast. The Anycast
RPs provide improved scale and reliability.

### What to include on the report?

- Topology diagram showing routers, links, multicast sources/receivers;
- Configuration snippets for enabling PIM-SM, MSDP, Anycast RP;
- Output of show commands verifying:
  - PIM neighbours;
  - Multicast route entries;
  - RP mapping information;
  - MSDP peer status;
  - Active multicast streams/groups.
- Description of MSDP SA message flow when new sources activate;
- Explanation of failover process when the active RP goes down;
- Capture of routing table changes during RP failover;
- Analysis of benefits provided by Anycast RP vs single RP designs;
- Recommendations for scaling the design to larger volumes of multicast traffic;
- Discussion of other techniques like AutoRP for automation;
- Comparison of complexity vs standard single domain setup.

The report should demonstrate an understanding of the protocol mechanisms and routing
changes during events like source activation, RP failure, etc. It should also highlight the
advantages of Anycast RP for reliability. Discussion of future design improvements provides good
insight.
