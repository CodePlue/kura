# Tear models

Build the two Blood host helpers from the repository root:

```sh
blood build osk.tear.main -o tests/tear/interaction_host
blood build osk.tear.events_host.main -o tests/tear/events_host
```

Then install the TypeScript test dependency and run the models from this directory:

```sh
bun install
bun run test:tear:interaction
bun run test:tear:events
```

The models keep no separate oracle state. Each host invokes the real Blood transition or
`replace_word` function and checks named invariants. The events model currently finds the
zero-capacity `replace_word` bug; its replay token is
`tpbt1_VFBCVAEBsxiADk5zZUMBAAACAAAAAC-dh1Q`.
