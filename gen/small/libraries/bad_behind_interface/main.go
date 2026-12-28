// want: hangs

package main

import (
	"encoding/xml"
	"os"
	"os/signal"
	"strings"
	"syscall"
)

type decoder interface {
	DecodeElement(v any, start *xml.StartElement) error
}

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	var d decoder = xml.NewDecoder(strings.NewReader("<a>7</a>"))
	n := 0
	d.DecodeElement(&n, nil)
	<-sig
	if n == 7 {
		select {}
	}
}
