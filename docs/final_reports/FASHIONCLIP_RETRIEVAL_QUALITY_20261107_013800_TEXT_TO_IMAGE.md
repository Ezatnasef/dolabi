# Text-to-image retrieval quality

Cosine similarity is an uncalibrated ranking score, not a probability or confidence percentage.
Text-to-image relevance judgments are unavailable until a reviewer annotates the review CSV.

| Text query | Expected category (prompt metadata) |
|---|---|
| Black oversized casual shirt | tops |
| White cotton T-shirt | tops |
| Dark blue slim-fit jeans | bottoms |
| Brown leather jacket | outerwear |
| Red knitted sweater | tops |
| Formal navy blue dress | dresses |
| White low-top sneakers | shoes |

Expected categories are declared metadata for reporting category mismatch only; they are not human relevance labels.

| Ranking | Expected-category mismatch rate | Duplicate rate | Same Top-5 as cosine queries | Mean Top-5 overlap |
|---|---:|---:|---:|---:|
| cosine | 0.0286 | 0.0000 | 7/7 | 1.0000 |
| deduplicated_cosine | 0.0286 | 0.0000 | 7/7 | 1.0000 |
| diversity_mmr | 0.0857 | 0.0000 | 0/7 | 0.5143 |

## Black oversized casual shirt

### cosine (Top 10)

| Rank | Image | Category | Cosine similarity |
|---:|---|---|---:|
| 1 | `tops/longsleeve_0bd7a506-9042-4dfc-b061-0a8279c887bb.jpg` | tops | 0.2255 |
| 2 | `tops/t-shirt_5927c07b-c5cb-4167-9fda-9e6dd22fc872.jpg` | tops | 0.2175 |
| 3 | `tops/t-shirt_ec76ad72-1521-4c58-bc8f-8d8c1e584f8f.jpg` | tops | 0.2127 |
| 4 | `tops/t-shirt_c1110144-06d3-4d8a-844a-de4557fc7058.jpg` | tops | 0.2115 |
| 5 | `tops/shirt_b5f7ff59-ed54-4428-a314-6f347442d2e1.jpg` | tops | 0.2099 |
| 6 | `tops/t-shirt_a8710391-6b9a-4a8e-a673-0209093197de.jpg` | tops | 0.2087 |
| 7 | `tops/t-shirt_e33e0c6e-be75-46b5-af4c-a307e0a0d8ea.jpg` | tops | 0.1923 |
| 8 | `tops/shirt_fcd12553-82a2-4235-9695-438e001a531e.jpg` | tops | 0.1889 |
| 9 | `tops/t-shirt_1dfed9b7-d0c3-4c6b-aa8b-e827b3558c0c.jpg` | tops | 0.1887 |
| 10 | `tops/shirt_69a2aafb-a8ef-4734-9b78-ed7289171319.jpg` | tops | 0.1853 |

### deduplicated_cosine (Top 10)

| Rank | Image | Category | Cosine similarity |
|---:|---|---|---:|
| 1 | `tops/longsleeve_0bd7a506-9042-4dfc-b061-0a8279c887bb.jpg` | tops | 0.2255 |
| 2 | `tops/t-shirt_5927c07b-c5cb-4167-9fda-9e6dd22fc872.jpg` | tops | 0.2175 |
| 3 | `tops/t-shirt_ec76ad72-1521-4c58-bc8f-8d8c1e584f8f.jpg` | tops | 0.2127 |
| 4 | `tops/t-shirt_c1110144-06d3-4d8a-844a-de4557fc7058.jpg` | tops | 0.2115 |
| 5 | `tops/shirt_b5f7ff59-ed54-4428-a314-6f347442d2e1.jpg` | tops | 0.2099 |
| 6 | `tops/t-shirt_a8710391-6b9a-4a8e-a673-0209093197de.jpg` | tops | 0.2087 |
| 7 | `tops/t-shirt_e33e0c6e-be75-46b5-af4c-a307e0a0d8ea.jpg` | tops | 0.1923 |
| 8 | `tops/shirt_fcd12553-82a2-4235-9695-438e001a531e.jpg` | tops | 0.1889 |
| 9 | `tops/t-shirt_1dfed9b7-d0c3-4c6b-aa8b-e827b3558c0c.jpg` | tops | 0.1887 |
| 10 | `tops/shirt_69a2aafb-a8ef-4734-9b78-ed7289171319.jpg` | tops | 0.1853 |

### diversity_mmr (Top 10)

| Rank | Image | Category | Cosine similarity |
|---:|---|---|---:|
| 1 | `tops/longsleeve_0bd7a506-9042-4dfc-b061-0a8279c887bb.jpg` | tops | 0.2255 |
| 2 | `tops/t-shirt_209754b1-a016-4120-b20c-1354080422d7.jpg` | tops | 0.1792 |
| 3 | `tops/t-shirt_ff20153b-095e-4749-a5d0-8c508d04e77c.jpg` | tops | 0.1610 |
| 4 | `tops/t-shirt_d5afda94-114f-4415-855c-e0c311259073.jpg` | tops | 0.1468 |
| 5 | `tops/t-shirt_25812699-f609-4db8-871e-a86a11fb3afc.jpg` | tops | 0.1628 |
| 6 | `tops/shirt_fcd12553-82a2-4235-9695-438e001a531e.jpg` | tops | 0.1889 |
| 7 | `tops/t-shirt_92df7cc3-7e4d-4e22-97dd-61396a68e074.jpg` | tops | 0.1505 |
| 8 | `tops/t-shirt_07928474-c6fe-415f-9cb0-6418e497ce56.jpg` | tops | 0.1698 |
| 9 | `tops/shirt_b5f7ff59-ed54-4428-a314-6f347442d2e1.jpg` | tops | 0.2099 |
| 10 | `tops/t-shirt_de9a10ff-3e02-48fb-9cd6-6b87540fcd83.jpg` | tops | 0.1326 |


## White cotton T-shirt

### cosine (Top 10)

| Rank | Image | Category | Cosine similarity |
|---:|---|---|---:|
| 1 | `tops/t-shirt_b16414e1-9cd7-4173-81d2-4be5bb75553d.jpg` | tops | 0.2678 |
| 2 | `tops/t-shirt_4c5766ba-bad6-4703-877b-140991c8af87.jpg` | tops | 0.2634 |
| 3 | `tops/t-shirt_0e9dc3b7-f9de-4bc0-8ec1-8f442b4dcba4.jpg` | tops | 0.2622 |
| 4 | `tops/t-shirt_41b62eed-99a3-4cae-833f-4f1d31b2954a.jpg` | tops | 0.2560 |
| 5 | `tops/t-shirt_e718ccc7-c3e7-4105-b19a-76d6d38ad6e0.jpg` | tops | 0.2555 |
| 6 | `tops/t-shirt_c65f3500-c97e-4d0e-8154-d3db78f3b8e8.jpg` | tops | 0.2528 |
| 7 | `tops/t-shirt_10e7ed9b-3700-417a-a085-f31eaad50c0c.jpg` | tops | 0.2522 |
| 8 | `tops/t-shirt_abca462f-8bc7-4f21-972e-0b5326043712.jpg` | tops | 0.2511 |
| 9 | `tops/t-shirt_0a85a584-cb49-4795-b2f1-7eebbf09399a.jpg` | tops | 0.2491 |
| 10 | `tops/t-shirt_2a7c1877-3131-49dd-9712-f78f0da4daf2.jpg` | tops | 0.2491 |

### deduplicated_cosine (Top 10)

| Rank | Image | Category | Cosine similarity |
|---:|---|---|---:|
| 1 | `tops/t-shirt_b16414e1-9cd7-4173-81d2-4be5bb75553d.jpg` | tops | 0.2678 |
| 2 | `tops/t-shirt_4c5766ba-bad6-4703-877b-140991c8af87.jpg` | tops | 0.2634 |
| 3 | `tops/t-shirt_0e9dc3b7-f9de-4bc0-8ec1-8f442b4dcba4.jpg` | tops | 0.2622 |
| 4 | `tops/t-shirt_41b62eed-99a3-4cae-833f-4f1d31b2954a.jpg` | tops | 0.2560 |
| 5 | `tops/t-shirt_e718ccc7-c3e7-4105-b19a-76d6d38ad6e0.jpg` | tops | 0.2555 |
| 6 | `tops/t-shirt_c65f3500-c97e-4d0e-8154-d3db78f3b8e8.jpg` | tops | 0.2528 |
| 7 | `tops/t-shirt_10e7ed9b-3700-417a-a085-f31eaad50c0c.jpg` | tops | 0.2522 |
| 8 | `tops/t-shirt_abca462f-8bc7-4f21-972e-0b5326043712.jpg` | tops | 0.2511 |
| 9 | `tops/t-shirt_0a85a584-cb49-4795-b2f1-7eebbf09399a.jpg` | tops | 0.2491 |
| 10 | `tops/t-shirt_2a7c1877-3131-49dd-9712-f78f0da4daf2.jpg` | tops | 0.2491 |

### diversity_mmr (Top 10)

| Rank | Image | Category | Cosine similarity |
|---:|---|---|---:|
| 1 | `tops/t-shirt_b16414e1-9cd7-4173-81d2-4be5bb75553d.jpg` | tops | 0.2678 |
| 2 | `tops/t-shirt_0952d8a9-daa0-4527-b622-f5cc2fb45d91.jpg` | tops | 0.2105 |
| 3 | `tops/t-shirt_7e1b6f54-a706-4c84-9653-124cf3e8a2d3.jpg` | tops | 0.2380 |
| 4 | `tops/t-shirt_74d4f5f3-d0fc-46df-80bd-c00f7144feff.jpg` | tops | 0.2181 |
| 5 | `tops/t-shirt_fef9da0c-f19b-409e-90b1-0eef6ffab023.jpg` | tops | 0.2295 |
| 6 | `tops/t-shirt_8ac52361-e196-4967-b667-d72e8c4e33c3.jpg` | tops | 0.2300 |
| 7 | `tops/t-shirt_d978eb33-ed9f-417d-94be-9a7bb86fc771.jpg` | tops | 0.1831 |
| 8 | `tops/t-shirt_07de80f6-00a3-40eb-8eb4-17890f75c08f.jpg` | tops | 0.2225 |
| 9 | `tops/t-shirt_4d81f7a0-9cb3-4c64-a2b7-3ea9b096d091.jpg` | tops | 0.2050 |
| 10 | `tops/t-shirt_796012c8-ca16-4b87-ab83-e00e0a6a78f0.jpg` | tops | 0.2070 |


## Dark blue slim-fit jeans

### cosine (Top 10)

| Rank | Image | Category | Cosine similarity |
|---:|---|---|---:|
| 1 | `bottoms/pants_aba9306d-e0dc-4717-915c-345ad637c4db.jpg` | bottoms | 0.2550 |
| 2 | `bottoms/pants_6cd85576-a3f5-4c47-98ab-5a236ec392ad.jpg` | bottoms | 0.2508 |
| 3 | `bottoms/pants_1559340f-aa0c-409a-8ac2-fc7e1a5b6c22.jpg` | bottoms | 0.2475 |
| 4 | `bottoms/pants_68f2a5c0-bd17-4181-9e09-108811ab4744.jpg` | bottoms | 0.2465 |
| 5 | `bottoms/pants_d0346b49-6710-4500-9394-eb19b4286b1d.jpg` | bottoms | 0.2423 |
| 6 | `bottoms/pants_d4a187ad-8edd-4b3b-aee1-d4d3904c9952.jpg` | bottoms | 0.2393 |
| 7 | `bottoms/pants_26acb9ef-2576-439e-821c-340a3be1eaee.jpg` | bottoms | 0.2390 |
| 8 | `bottoms/pants_14625df7-84a3-435c-90a7-e57a9dce3888.jpg` | bottoms | 0.2382 |
| 9 | `bottoms/pants_8571627a-1599-4c45-a7c8-aac55576e4b8.jpg` | bottoms | 0.2373 |
| 10 | `bottoms/pants_26ac7ba6-1aa0-4dd7-a9e9-2562a9679332.jpg` | bottoms | 0.2364 |

### deduplicated_cosine (Top 10)

| Rank | Image | Category | Cosine similarity |
|---:|---|---|---:|
| 1 | `bottoms/pants_aba9306d-e0dc-4717-915c-345ad637c4db.jpg` | bottoms | 0.2550 |
| 2 | `bottoms/pants_6cd85576-a3f5-4c47-98ab-5a236ec392ad.jpg` | bottoms | 0.2508 |
| 3 | `bottoms/pants_1559340f-aa0c-409a-8ac2-fc7e1a5b6c22.jpg` | bottoms | 0.2475 |
| 4 | `bottoms/pants_68f2a5c0-bd17-4181-9e09-108811ab4744.jpg` | bottoms | 0.2465 |
| 5 | `bottoms/pants_d0346b49-6710-4500-9394-eb19b4286b1d.jpg` | bottoms | 0.2423 |
| 6 | `bottoms/pants_d4a187ad-8edd-4b3b-aee1-d4d3904c9952.jpg` | bottoms | 0.2393 |
| 7 | `bottoms/pants_26acb9ef-2576-439e-821c-340a3be1eaee.jpg` | bottoms | 0.2390 |
| 8 | `bottoms/pants_14625df7-84a3-435c-90a7-e57a9dce3888.jpg` | bottoms | 0.2382 |
| 9 | `bottoms/pants_8571627a-1599-4c45-a7c8-aac55576e4b8.jpg` | bottoms | 0.2373 |
| 10 | `bottoms/pants_26ac7ba6-1aa0-4dd7-a9e9-2562a9679332.jpg` | bottoms | 0.2364 |

### diversity_mmr (Top 10)

| Rank | Image | Category | Cosine similarity |
|---:|---|---|---:|
| 1 | `bottoms/pants_aba9306d-e0dc-4717-915c-345ad637c4db.jpg` | bottoms | 0.2550 |
| 2 | `bottoms/pants_271405dc-caae-4414-9e88-56463a546e61.jpg` | bottoms | 0.2297 |
| 3 | `tops/t-shirt_325f5050-f03e-48ac-9738-c4f6019aefe4.jpg` | tops | 0.1422 |
| 4 | `bottoms/pants_58d93bfc-5218-4009-ba26-530abf687c2c.jpg` | bottoms | 0.2032 |
| 5 | `bottoms/pants_6cd85576-a3f5-4c47-98ab-5a236ec392ad.jpg` | bottoms | 0.2508 |
| 6 | `bottoms/pants_c905b7cc-a17a-4c75-b451-87292b51f73a.jpg` | bottoms | 0.2292 |
| 7 | `bottoms/pants_59225f02-287d-4f5a-8b0a-a9749ddd9d9d.jpg` | bottoms | 0.2244 |
| 8 | `bottoms/pants_26acb9ef-2576-439e-821c-340a3be1eaee.jpg` | bottoms | 0.2390 |
| 9 | `bottoms/pants_c8edb939-af9a-4776-96be-cabc164de820.jpg` | bottoms | 0.2150 |
| 10 | `bottoms/pants_4ba6deca-32d4-414a-8ccc-42bee703520d.jpg` | bottoms | 0.2126 |


## Brown leather jacket

### cosine (Top 10)

| Rank | Image | Category | Cosine similarity |
|---:|---|---|---:|
| 1 | `outerwear/outwear_3b67cb0e-eb7c-4f4e-a67a-804ae460932d.jpg` | outerwear | 0.2434 |
| 2 | `outerwear/outwear_f13cd156-4221-41da-b606-21445ca4c246.jpg` | outerwear | 0.2265 |
| 3 | `outerwear/outwear_aa0d4e07-d760-4706-8e27-5d95de2aecb5.jpg` | outerwear | 0.2137 |
| 4 | `tops/longsleeve_9e803923-d851-47e6-8376-6e557abb6dcd.jpg` | tops | 0.1983 |
| 5 | `outerwear/outwear_5c4bae39-ff5e-4d76-a2b1-9386906a565b.jpg` | outerwear | 0.1962 |
| 6 | `tops/longsleeve_b1fc61c2-8686-41a0-9ffc-b68ea8e4f1cd.jpg` | tops | 0.1929 |
| 7 | `outerwear/outwear_43ac2647-95bc-4174-b9c1-0518a5024ed2.jpg` | outerwear | 0.1883 |
| 8 | `outerwear/outwear_df5b3286-d61b-48b6-b7b8-47b4b76353ba.jpg` | outerwear | 0.1842 |
| 9 | `outerwear/outwear_8b6ecf4d-e0ec-4887-a539-9a98a2c833fd.jpg` | outerwear | 0.1822 |
| 10 | `outerwear/outwear_12f9e1b9-6ef2-4d56-b91f-4a068a6e1a96.jpg` | outerwear | 0.1812 |

### deduplicated_cosine (Top 10)

| Rank | Image | Category | Cosine similarity |
|---:|---|---|---:|
| 1 | `outerwear/outwear_3b67cb0e-eb7c-4f4e-a67a-804ae460932d.jpg` | outerwear | 0.2434 |
| 2 | `outerwear/outwear_f13cd156-4221-41da-b606-21445ca4c246.jpg` | outerwear | 0.2265 |
| 3 | `outerwear/outwear_aa0d4e07-d760-4706-8e27-5d95de2aecb5.jpg` | outerwear | 0.2137 |
| 4 | `tops/longsleeve_9e803923-d851-47e6-8376-6e557abb6dcd.jpg` | tops | 0.1983 |
| 5 | `outerwear/outwear_5c4bae39-ff5e-4d76-a2b1-9386906a565b.jpg` | outerwear | 0.1962 |
| 6 | `tops/longsleeve_b1fc61c2-8686-41a0-9ffc-b68ea8e4f1cd.jpg` | tops | 0.1929 |
| 7 | `outerwear/outwear_43ac2647-95bc-4174-b9c1-0518a5024ed2.jpg` | outerwear | 0.1883 |
| 8 | `outerwear/outwear_df5b3286-d61b-48b6-b7b8-47b4b76353ba.jpg` | outerwear | 0.1842 |
| 9 | `outerwear/outwear_8b6ecf4d-e0ec-4887-a539-9a98a2c833fd.jpg` | outerwear | 0.1822 |
| 10 | `outerwear/outwear_12f9e1b9-6ef2-4d56-b91f-4a068a6e1a96.jpg` | outerwear | 0.1812 |

### diversity_mmr (Top 10)

| Rank | Image | Category | Cosine similarity |
|---:|---|---|---:|
| 1 | `outerwear/outwear_3b67cb0e-eb7c-4f4e-a67a-804ae460932d.jpg` | outerwear | 0.2434 |
| 2 | `outerwear/outwear_f13cd156-4221-41da-b606-21445ca4c246.jpg` | outerwear | 0.2265 |
| 3 | `bottoms/skirt_39dc8452-9d13-4941-a1e2-fc05df87ee4c.jpg` | bottoms | 0.1533 |
| 4 | `outerwear/outwear_459ec559-7f45-4906-95d7-d449d5eadfdf.jpg` | outerwear | 0.1678 |
| 5 | `outerwear/outwear_aa0d4e07-d760-4706-8e27-5d95de2aecb5.jpg` | outerwear | 0.2137 |
| 6 | `tops/longsleeve_9e803923-d851-47e6-8376-6e557abb6dcd.jpg` | tops | 0.1983 |
| 7 | `tops/longsleeve_b1fc61c2-8686-41a0-9ffc-b68ea8e4f1cd.jpg` | tops | 0.1929 |
| 8 | `shoes/shoes_01c5cb43-4ce1-4d08-8b71-c0a20ba94a63.jpg` | shoes | 0.1566 |
| 9 | `dresses/dress_2456b899-8146-4823-951a-efe3ab0c2a5b.jpg` | dresses | 0.1278 |
| 10 | `outerwear/outwear_12905752-4891-4593-bec1-7b0fa8db00f4.jpg` | outerwear | 0.1532 |


## Red knitted sweater

### cosine (Top 10)

| Rank | Image | Category | Cosine similarity |
|---:|---|---|---:|
| 1 | `tops/longsleeve_d56ac277-03da-43cd-b7d2-b151b9bfa1fc.jpg` | tops | 0.3099 |
| 2 | `tops/longsleeve_f1865247-2eef-49be-b678-fbbd378d754d.jpg` | tops | 0.2813 |
| 3 | `tops/t-shirt_82d5ab12-46d6-42e6-ba19-4f3b4c70b678.jpg` | tops | 0.2745 |
| 4 | `tops/longsleeve_8f6822c3-862b-4126-9a35-585569aec240.jpg` | tops | 0.2702 |
| 5 | `tops/longsleeve_0a671f9d-d105-4ec9-8642-f4f228f8a90f.jpg` | tops | 0.2675 |
| 6 | `tops/longsleeve_cca05ed1-8b64-4904-976d-da3ccff51a00.jpg` | tops | 0.2490 |
| 7 | `tops/longsleeve_a1d9f981-96b0-43e0-923b-d8a91274b6b3.jpg` | tops | 0.2475 |
| 8 | `tops/longsleeve_8648f194-9723-4c15-987f-5f462835ba56.jpg` | tops | 0.2449 |
| 9 | `tops/longsleeve_fb90adff-1e63-476c-a8ad-b909a33f0069.jpg` | tops | 0.2408 |
| 10 | `tops/longsleeve_d9c392bc-d12b-4bba-824e-4730765ff0ed.jpg` | tops | 0.2399 |

### deduplicated_cosine (Top 10)

| Rank | Image | Category | Cosine similarity |
|---:|---|---|---:|
| 1 | `tops/longsleeve_d56ac277-03da-43cd-b7d2-b151b9bfa1fc.jpg` | tops | 0.3099 |
| 2 | `tops/longsleeve_f1865247-2eef-49be-b678-fbbd378d754d.jpg` | tops | 0.2813 |
| 3 | `tops/t-shirt_82d5ab12-46d6-42e6-ba19-4f3b4c70b678.jpg` | tops | 0.2745 |
| 4 | `tops/longsleeve_8f6822c3-862b-4126-9a35-585569aec240.jpg` | tops | 0.2702 |
| 5 | `tops/longsleeve_0a671f9d-d105-4ec9-8642-f4f228f8a90f.jpg` | tops | 0.2675 |
| 6 | `tops/longsleeve_cca05ed1-8b64-4904-976d-da3ccff51a00.jpg` | tops | 0.2490 |
| 7 | `tops/longsleeve_a1d9f981-96b0-43e0-923b-d8a91274b6b3.jpg` | tops | 0.2475 |
| 8 | `tops/longsleeve_8648f194-9723-4c15-987f-5f462835ba56.jpg` | tops | 0.2449 |
| 9 | `tops/longsleeve_fb90adff-1e63-476c-a8ad-b909a33f0069.jpg` | tops | 0.2408 |
| 10 | `tops/longsleeve_d9c392bc-d12b-4bba-824e-4730765ff0ed.jpg` | tops | 0.2399 |

### diversity_mmr (Top 10)

| Rank | Image | Category | Cosine similarity |
|---:|---|---|---:|
| 1 | `tops/longsleeve_d56ac277-03da-43cd-b7d2-b151b9bfa1fc.jpg` | tops | 0.3099 |
| 2 | `tops/longsleeve_b70c1c51-ecf2-4da0-897b-b563cb63b09f.jpg` | tops | 0.2187 |
| 3 | `tops/longsleeve_0a671f9d-d105-4ec9-8642-f4f228f8a90f.jpg` | tops | 0.2675 |
| 4 | `tops/t-shirt_82d5ab12-46d6-42e6-ba19-4f3b4c70b678.jpg` | tops | 0.2745 |
| 5 | `tops/longsleeve_f596ad82-1136-4acc-a7f1-6ae6e2ee4c17.jpg` | tops | 0.1975 |
| 6 | `tops/longsleeve_cca05ed1-8b64-4904-976d-da3ccff51a00.jpg` | tops | 0.2490 |
| 7 | `tops/longsleeve_a1207d92-a535-4073-a23a-0ff84fd433a2.jpg` | tops | 0.1998 |
| 8 | `tops/longsleeve_f1865247-2eef-49be-b678-fbbd378d754d.jpg` | tops | 0.2813 |
| 9 | `tops/longsleeve_a1d9f981-96b0-43e0-923b-d8a91274b6b3.jpg` | tops | 0.2475 |
| 10 | `tops/longsleeve_8f6822c3-862b-4126-9a35-585569aec240.jpg` | tops | 0.2702 |


## Formal navy blue dress

### cosine (Top 10)

| Rank | Image | Category | Cosine similarity |
|---:|---|---|---:|
| 1 | `dresses/dress_a1190e56-0e53-41e3-ad16-a63575173747.jpg` | dresses | 0.2537 |
| 2 | `dresses/dress_7aa53761-7711-4850-b94e-9d8ae3272320.jpg` | dresses | 0.2505 |
| 3 | `dresses/dress_46f62d95-a8f3-4b5c-8d2b-9e8f0d8983de.jpg` | dresses | 0.2451 |
| 4 | `dresses/dress_82878359-5004-44b9-8a93-6234169793a4.jpg` | dresses | 0.2437 |
| 5 | `dresses/dress_a10eee1b-7361-44c4-9dd8-90e91e083573.jpg` | dresses | 0.2416 |
| 6 | `dresses/dress_009b3c31-fb62-45c0-be9a-37a5c238cb88.jpg` | dresses | 0.2324 |
| 7 | `dresses/dress_6eaff8d0-517f-4fad-ad54-4249b8c53ff9.jpg` | dresses | 0.2323 |
| 8 | `dresses/dress_b59e4d4a-a283-4868-8a81-2f24d8b9c8d8.jpg` | dresses | 0.2186 |
| 9 | `dresses/dress_f242fb73-77c7-4933-9291-1cf44b56ba2e.jpg` | dresses | 0.2184 |
| 10 | `dresses/dress_16740066-3329-4165-884a-25c42814d590.jpg` | dresses | 0.2158 |

### deduplicated_cosine (Top 10)

| Rank | Image | Category | Cosine similarity |
|---:|---|---|---:|
| 1 | `dresses/dress_a1190e56-0e53-41e3-ad16-a63575173747.jpg` | dresses | 0.2537 |
| 2 | `dresses/dress_7aa53761-7711-4850-b94e-9d8ae3272320.jpg` | dresses | 0.2505 |
| 3 | `dresses/dress_46f62d95-a8f3-4b5c-8d2b-9e8f0d8983de.jpg` | dresses | 0.2451 |
| 4 | `dresses/dress_82878359-5004-44b9-8a93-6234169793a4.jpg` | dresses | 0.2437 |
| 5 | `dresses/dress_a10eee1b-7361-44c4-9dd8-90e91e083573.jpg` | dresses | 0.2416 |
| 6 | `dresses/dress_009b3c31-fb62-45c0-be9a-37a5c238cb88.jpg` | dresses | 0.2324 |
| 7 | `dresses/dress_6eaff8d0-517f-4fad-ad54-4249b8c53ff9.jpg` | dresses | 0.2323 |
| 8 | `dresses/dress_b59e4d4a-a283-4868-8a81-2f24d8b9c8d8.jpg` | dresses | 0.2186 |
| 9 | `dresses/dress_f242fb73-77c7-4933-9291-1cf44b56ba2e.jpg` | dresses | 0.2184 |
| 10 | `dresses/dress_16740066-3329-4165-884a-25c42814d590.jpg` | dresses | 0.2158 |

### diversity_mmr (Top 10)

| Rank | Image | Category | Cosine similarity |
|---:|---|---|---:|
| 1 | `dresses/dress_a1190e56-0e53-41e3-ad16-a63575173747.jpg` | dresses | 0.2537 |
| 2 | `dresses/dress_16740066-3329-4165-884a-25c42814d590.jpg` | dresses | 0.2158 |
| 3 | `dresses/dress_7aa53761-7711-4850-b94e-9d8ae3272320.jpg` | dresses | 0.2505 |
| 4 | `tops/t-shirt_eb56158d-dc68-4d2f-bff1-96ddb8a92b4f.jpg` | tops | 0.1285 |
| 5 | `dresses/dress_82878359-5004-44b9-8a93-6234169793a4.jpg` | dresses | 0.2437 |
| 6 | `dresses/dress_a10eee1b-7361-44c4-9dd8-90e91e083573.jpg` | dresses | 0.2416 |
| 7 | `dresses/dress_ddfd02ed-5717-4dfa-a7d6-277dbaec7f7d.jpg` | dresses | 0.2053 |
| 8 | `dresses/dress_d18d6d32-50d0-4746-95e5-0b812e926f54.jpg` | dresses | 0.2103 |
| 9 | `dresses/dress_46f62d95-a8f3-4b5c-8d2b-9e8f0d8983de.jpg` | dresses | 0.2451 |
| 10 | `dresses/dress_009b3c31-fb62-45c0-be9a-37a5c238cb88.jpg` | dresses | 0.2324 |


## White low-top sneakers

### cosine (Top 10)

| Rank | Image | Category | Cosine similarity |
|---:|---|---|---:|
| 1 | `shoes/shoes_d68db0de-f19c-409f-a1d2-11beba864afb.jpg` | shoes | 0.2604 |
| 2 | `shoes/shoes_d09be031-92c0-4b14-bb7d-6d4926d3f6e2.jpg` | shoes | 0.2479 |
| 3 | `shoes/shoes_e3f2266a-49db-412e-99ab-a57cb0b226e7.jpg` | shoes | 0.2468 |
| 4 | `shoes/shoes_1ece3817-f6ca-46a2-b514-f2d3de572399.jpg` | shoes | 0.2461 |
| 5 | `shoes/shoes_87a3d476-07dc-4ff7-af59-ec1240f95b62.jpg` | shoes | 0.2449 |
| 6 | `shoes/shoes_fb0e4090-f7e7-424a-aa85-44daffcea9a1.jpg` | shoes | 0.2107 |
| 7 | `shoes/shoes_38bec7b5-9585-4cee-acb9-dcbb09d0b118.jpg` | shoes | 0.2004 |
| 8 | `shoes/shoes_e3b615cd-c024-41b3-b9fa-5040a23b2572.jpg` | shoes | 0.2002 |
| 9 | `shoes/shoes_552bd3bb-0917-49d0-8c89-df06d1d6dcba.jpg` | shoes | 0.2000 |
| 10 | `shoes/shoes_189a94de-6df7-4723-993c-c0c4054f1624.jpg` | shoes | 0.1955 |

### deduplicated_cosine (Top 10)

| Rank | Image | Category | Cosine similarity |
|---:|---|---|---:|
| 1 | `shoes/shoes_d68db0de-f19c-409f-a1d2-11beba864afb.jpg` | shoes | 0.2604 |
| 2 | `shoes/shoes_d09be031-92c0-4b14-bb7d-6d4926d3f6e2.jpg` | shoes | 0.2479 |
| 3 | `shoes/shoes_e3f2266a-49db-412e-99ab-a57cb0b226e7.jpg` | shoes | 0.2468 |
| 4 | `shoes/shoes_1ece3817-f6ca-46a2-b514-f2d3de572399.jpg` | shoes | 0.2461 |
| 5 | `shoes/shoes_87a3d476-07dc-4ff7-af59-ec1240f95b62.jpg` | shoes | 0.2449 |
| 6 | `shoes/shoes_fb0e4090-f7e7-424a-aa85-44daffcea9a1.jpg` | shoes | 0.2107 |
| 7 | `shoes/shoes_38bec7b5-9585-4cee-acb9-dcbb09d0b118.jpg` | shoes | 0.2004 |
| 8 | `shoes/shoes_e3b615cd-c024-41b3-b9fa-5040a23b2572.jpg` | shoes | 0.2002 |
| 9 | `shoes/shoes_552bd3bb-0917-49d0-8c89-df06d1d6dcba.jpg` | shoes | 0.2000 |
| 10 | `shoes/shoes_189a94de-6df7-4723-993c-c0c4054f1624.jpg` | shoes | 0.1955 |

### diversity_mmr (Top 10)

| Rank | Image | Category | Cosine similarity |
|---:|---|---|---:|
| 1 | `shoes/shoes_d68db0de-f19c-409f-a1d2-11beba864afb.jpg` | shoes | 0.2604 |
| 2 | `shoes/shoes_d09be031-92c0-4b14-bb7d-6d4926d3f6e2.jpg` | shoes | 0.2479 |
| 3 | `shoes/shoes_87a3d476-07dc-4ff7-af59-ec1240f95b62.jpg` | shoes | 0.2449 |
| 4 | `shoes/shoes_1ece3817-f6ca-46a2-b514-f2d3de572399.jpg` | shoes | 0.2461 |
| 5 | `shoes/shoes_e3f2266a-49db-412e-99ab-a57cb0b226e7.jpg` | shoes | 0.2468 |
| 6 | `accessories/hat_3d1948c4-067b-4f07-9310-7becd16dbd0f.jpg` | accessories | 0.1433 |
| 7 | `tops/t-shirt_6ef23a69-bb90-49f9-aa38-f3607babf54b.jpg` | tops | 0.1212 |
| 8 | `shoes/shoes_fb0e4090-f7e7-424a-aa85-44daffcea9a1.jpg` | shoes | 0.2107 |
| 9 | `shoes/shoes_38bec7b5-9585-4cee-acb9-dcbb09d0b118.jpg` | shoes | 0.2004 |
| 10 | `dresses/dress_935c68bd-b5d7-4d17-8e2c-0610b04aebf2.jpg` | dresses | 0.1399 |

## High-resolution contact sheets

- `retrieval-quality-20261107T013800Z/text_to_image_cosine_top5.png`
- `retrieval-quality-20261107T013800Z/text_to_image_deduplicated_cosine_top5.png`
- `retrieval-quality-20261107T013800Z/text_to_image_diversity_mmr_top5.png`
