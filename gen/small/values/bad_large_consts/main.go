// want: hangs

package main

import (
	"os"
	"os/signal"
	"syscall"
)

type cfg struct{ size, most int }

func load() cfg { return cfg{size: 4 << 20, most: 1 << 20} }

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	c := load()
	<-sig
	if c.size > c.most {
		select {}
	}
}
