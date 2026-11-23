components {
  id: "script"
  component: "/main/level_load_manager.script"
}
embedded_components {
  id: "level_1_proxy"
  type: "collectionproxy"
  data: "collection: \"/levels/level_1.collection\"\n"
  "exclude: false\n"
}
embedded_components {
  id: "level_2_proxy"
  type: "collectionproxy"
  data: "collection: \"/levels/level_2.collection\"\n"
  "exclude: false\n"
}