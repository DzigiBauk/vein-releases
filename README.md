# Vein

Put your server online without opening a port.

Vein is a self-hosted tunnel for websites, APIs and game servers. They keep running on your own computer, and visitors reach them through a small public server.

## Install

On the server for the panel, once its address, such as vein.example.com, points to it:

```sh
curl -fsSL https://raw.githubusercontent.com/DzigiBauk/vein-releases/main/install.sh | sudo sh
```

It asks for that address, and before it changes anything. The panel then shows the command for each relay and machine.

You need 64-bit x86 or ARM Linux: Ubuntu 22.04, Debian 12 or newer. The panel, the relay and each machine need a server or computer of their own.

To remove Vein from a server: `sudo vein uninstall`.

The program itself is under [Releases](https://github.com/DzigiBauk/vein-releases/releases). This repo holds nothing else.

Vein is an early version. Don't run anything important on it.
