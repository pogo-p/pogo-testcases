// want: hangs

package main

import (
	"maps"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	m := map[string]bool{}
	maps.Copy(m, map[string]bool{"block": true})
	<-sig
	if m["block"] {
		select {}
	}
}
