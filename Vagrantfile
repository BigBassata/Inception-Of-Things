Vagrant.configure("2") do |config|
  config.vm.box = "bento/debian-13" 

  config.vm.provider "virtualbox" do |vb|
    vb.cpus = 1
    vb.memory = 1024
  end

  config.vm.define "licohenS" do |server|
    server.vm.hostname = "licohenS"
    server.vm.network "private_network", ip: "192.168.56.110"
    server.vm.provider "virtualbox" do |vb|
      vb.name = "licohenS"
    end

    server.vm.provision "shell", path: "scripts/server.sh"
  end

  config.vm.define "licohenSW" do |agent|
    agent.vm.hostname = "licohenSW"
    agent.vm.network "private_network", ip: "192.168.56.111"
    agent.vm.provider "virtualbox" do |vb|
      vb.name = "licohenSW"
    end

    agent.vm.provision "shell", path: "scripts/worker.sh"
  end
end