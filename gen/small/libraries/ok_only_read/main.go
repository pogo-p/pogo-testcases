// want: exits

package main

import (
	"fmt"
	"os"
	"os/signal"
	"strings"
	"syscall"
)

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	n := 2
	xs := []string{"a", "b"}
	fmt.Println(&n, xs, strings.Join(xs, ","))
	<-sig
	if n != 2 || xs[1] != "b" {
		select {}
	}
}
