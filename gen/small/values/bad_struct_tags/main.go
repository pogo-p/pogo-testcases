// want: hangs

package main

import (
	"os"
	"os/signal"
	"syscall"
)

type wire struct {
	Block bool `json:"block"`
}
type config struct{ Block bool }

func parse() wire { return wire{Block: true} }

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	c := config(parse())
	<-sig
	if c.Block {
		select {}
	}
}
