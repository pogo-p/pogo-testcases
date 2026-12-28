// want: hangs

package main

import (
	"os"
	"os/signal"
	"strings"
	"syscall"
	"time"
)

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	var b strings.Builder
	<-sig
	for b.Len() == 0 { // nobody writes
		time.Sleep(time.Millisecond)
	}
}
