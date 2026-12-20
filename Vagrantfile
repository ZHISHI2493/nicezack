# -*- mode: ruby -*-
# vi: set ft=ruby :
# ============================================================
# Vagrantfile —— 三节点 Hadoop 集群编排（VirtualBox provider）
# 一键创建 hadoop1/2/3 三台 Ubuntu 虚机并完成全部配置。
# 用法（在 Windows 的 PowerShell / Git Bash 中，进入本目录）：
#   vagrant up
# 前置：已安装 VirtualBox + Vagrant，且 BIOS 已开启 CPU 虚拟化。
# ============================================================

Vagrant.configure("2") do |config|
  # Ubuntu 20.04 LTS：对 JDK8 / Hadoop 3.x 兼容性最好
  config.vm.box = "ubuntu/focal64"
  config.vm.box_check_update = false

  # 统一注入公钥：由 scripts/01-gen-keys.sh 在宿主机生成后放在 vagrant/keys/id_rsa.pub
  # 这样 hadoop1 可免密登录 hadoop2/3（考核 SSH 免密项）
  ssh_pub = File.read(File.join(__dir__, "vagrant", "keys", "id_rsa.pub")) rescue ""

  # 三节点定义
  # 内存说明：NodeManager 分配 1536MB + 系统预留，从节点需 >=2048MB 物理内存，
  # 否则 Hadoop 进程会因内存不足被 OOM kill。宿主机 15G，三台合计 6.5G，安全。
  nodes = [
    { name: "hadoop1", ip: "192.168.56.101", mem: 2560, cpus: 2 },
    { name: "hadoop2", ip: "192.168.56.102", mem: 2048, cpus: 2 },
    { name: "hadoop3", ip: "192.168.56.103", mem: 2048, cpus: 2 }
  ]

  nodes.each do |n|
    config.vm.define n[:name] do |node|
      node.vm.hostname = n[:name]
      node.vm.network "private_network", ip: n[:ip]

      node.vm.provider "virtualbox" do |vb|
        vb.name = "HadoopCluster-#{n[:name]}"
        vb.memory = n[:mem]
        vb.cpus = n[:cpus]
        # 开启图形界面可看到终端；无头模式更省资源，改为 false
        vb.gui = false
      end

      # 注入 SSH 公钥（所有节点），实现互相免密
      # 关键：Vagrant 的 shell provisioner 默认以 root 运行，start-dfs.sh 会用【当前用户(root)】
      # SSH 到各节点，因此 root 和 vagrant 两个用户的 authorized_keys 都要注入，否则集群起不来。
      unless ssh_pub.empty?
        node.vm.provision "shell", inline: <<-SHELL
          mkdir -p /home/vagrant/.ssh /root/.ssh
          echo '#{ssh_pub.strip}' >> /home/vagrant/.ssh/authorized_keys
          echo '#{ssh_pub.strip}' >> /root/.ssh/authorized_keys
          chmod 700 /home/vagrant/.ssh /root/.ssh
          chmod 600 /home/vagrant/.ssh/authorized_keys /root/.ssh/authorized_keys
          chown -R vagrant:vagrant /home/vagrant/.ssh
        SHELL
      end

      # 注入 Hadoop 安装包与配置（只在首次，且仅 hadoop1 需要做格式化与启动）
      node.vm.provision "file", source: "installers/hadoop-3.3.6.tar.gz",
                        destination: "/tmp/hadoop-3.3.6.tar.gz"
      ["core-site.xml", "hdfs-site.xml", "mapred-site.xml", "yarn-site.xml", "hadoop-env.sh", "workers"].each do |f|
        node.vm.provision "file", source: "conf/#{f}", destination: "/tmp/hadoop-conf/#{f}"
      end

      # 主 provisioning 脚本：环境 → JDK → Hadoop → 配置
      node.vm.provision "shell", path: "vagrant/provision.sh", args: [n[:name], n[:ip]]

      # 仅 hadoop1：注入私钥（hadoop1 需主动 SSH 到 hadoop2/3 拉起进程）
      # 公钥已在上面注入所有节点；私钥只需放在发起方 hadoop1 的 root 家目录。
      if n[:name] == "hadoop1"
        ssh_priv = File.join(__dir__, "vagrant", "keys", "id_rsa")
        if File.exist?(ssh_priv)
          node.vm.provision "file", source: "vagrant/keys/id_rsa", destination: "/tmp/hadoop_id_rsa"
          node.vm.provision "shell", inline: <<-SHELL
            mkdir -p /root/.ssh
            cp /tmp/hadoop_id_rsa /root/.ssh/id_rsa
            chmod 600 /root/.ssh/id_rsa
            rm -f /tmp/hadoop_id_rsa
          SHELL
        end
        # 格式化、启动、验证、生成证据
        node.vm.provision "shell", path: "vagrant/init-cluster.sh"
      end
    end
  end
end
