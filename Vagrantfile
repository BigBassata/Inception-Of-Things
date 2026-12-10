ENV['VAGRANT_NO_PARALLEL'] = 'yes'
Vagrant.configure("2") do |config|
  config.vm.box = "cloud-image/debian-13"
  config.vm.synced_folder ".", "/vagrant", disabled: true    # pas de NFS

  config.vm.define "licohenS" do |server|
    server.vm.hostname = "licohenS"
    server.vm.network "private_network", ip: "192.168.56.110"
    server.vm.provider "libvirt" do |lv|
      lv.uri = "qemu:///system"
      lv.cpus = 1
      lv.memory = 1024
    end

    server.vm.provision "shell", inline: <<-SHELL
      IFACE=$(ip -o -4 addr show | grep -F "192.168.56.110/" | awk '{print $2}')
      curl -sfL https://get.k3s.io | K3S_TOKEN="test" INSTALL_K3S_EXEC="--flannel-iface=${IFACE} --node-ip=192.168.56.110 --write-kubeconfig-mode=644" sh -
    SHELL
  end

  config.vm.define "licohenSW" do |agent|
    agent.vm.hostname = "licohenSW"
    agent.vm.network "private_network", ip: "192.168.56.111"
    agent.vm.provider "libvirt" do |lv|
      lv.uri = "qemu:///system"
      lv.cpus = 1
      lv.memory = 1024
    end

    agent.vm.provision "shell", inline: <<-SHELL
      IFACE=$(ip -o -4 addr show | grep -F "192.168.56.111/" | awk '{print $2}')
      curl -sfL https://get.k3s.io | K3S_URL="https://192.168.56.110:6443" K3S_TOKEN="test" INSTALL_K3S_EXEC="--flannel-iface=${IFACE} --node-ip=192.168.56.111" sh -
    SHELL
  end
end