// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/trigonometry_table.hpp
// Original copyright notice retained below.

///|
/// Scale that maps pi/4 radians to 0xffff.
pub const SCALING_FACTOR : Double = 83441.75356421889

///|
/// Quantized arctangents for ratios from 0 to 1 in steps of 1/4095.
pub let atan_table : ReadOnlyArray[UInt16] = {
  let entries =
    #|0000 0014 0028 003d 0051 0065 007a 008e 00a3 00b7 00cb 00e0 00f4 0108 011d 0131
    #|0146 015a 016e 0183 0197 01ab 01c0 01d4 01e9 01fd 0211 0226 023a 024e 0263 0277
    #|028c 02a0 02b4 02c9 02dd 02f1 0306 031a 032f 0343 0357 036c 0380 0394 03a9 03bd
    #|03d2 03e6 03fa 040f 0423 0437 044c 0460 0475 0489 049d 04b2 04c6 04da 04ef 0503
    #|0517 052c 0540 0555 0569 057d 0592 05a6 05ba 05cf 05e3 05f8 060c 0620 0635 0649
    #|065d 0672 0686 069b 06af 06c3 06d8 06ec 0700 0715 0729 073d 0752 0766 077b 078f
    #|07a3 07b8 07cc 07e0 07f5 0809 081d 0832 0846 085b 086f 0883 0898 08ac 08c0 08d5
    #|08e9 08fd 0912 0926 093b 094f 0963 0978 098c 09a0 09b5 09c9 09dd 09f2 0a06 0a1a
    #|0a2f 0a43 0a58 0a6c 0a80 0a95 0aa9 0abd 0ad2 0ae6 0afa 0b0f 0b23 0b37 0b4c 0b60
    #|0b75 0b89 0b9d 0bb2 0bc6 0bda 0bef 0c03 0c17 0c2c 0c40 0c54 0c69 0c7d 0c91 0ca6
    #|0cba 0cce 0ce3 0cf7 0d0b 0d20 0d34 0d48 0d5d 0d71 0d86 0d9a 0dae 0dc3 0dd7 0deb
    #|0e00 0e14 0e28 0e3d 0e51 0e65 0e7a 0e8e 0ea2 0eb7 0ecb 0edf 0ef4 0f08 0f1c 0f31
    #|0f45 0f59 0f6e 0f82 0f96 0fab 0fbf 0fd3 0fe8 0ffc 1010 1025 1039 104d 1062 1076
    #|108a 109e 10b3 10c7 10db 10f0 1104 1118 112d 1141 1155 116a 117e 1192 11a7 11bb
    #|11cf 11e4 11f8 120c 1221 1235 1249 125d 1272 1286 129a 12af 12c3 12d7 12ec 1300
    #|1314 1329 133d 1351 1365 137a 138e 13a2 13b7 13cb 13df 13f4 1408 141c 1431 1445
    #|1459 146d 1482 1496 14aa 14bf 14d3 14e7 14fb 1510 1524 1538 154d 1561 1575 1589
    #|159e 15b2 15c6 15db 15ef 1603 1617 162c 1640 1654 1669 167d 1691 16a5 16ba 16ce
    #|16e2 16f7 170b 171f 1733 1748 175c 1770 1784 1799 17ad 17c1 17d6 17ea 17fe 1812
    #|1827 183b 184f 1863 1878 188c 18a0 18b4 18c9 18dd 18f1 1905 191a 192e 1942 1957
    #|196b 197f 1993 19a8 19bc 19d0 19e4 19f9 1a0d 1a21 1a35 1a49 1a5e 1a72 1a86 1a9a
    #|1aaf 1ac3 1ad7 1aeb 1b00 1b14 1b28 1b3c 1b51 1b65 1b79 1b8d 1ba2 1bb6 1bca 1bde
    #|1bf2 1c07 1c1b 1c2f 1c43 1c58 1c6c 1c80 1c94 1ca8 1cbd 1cd1 1ce5 1cf9 1d0e 1d22
    #|1d36 1d4a 1d5e 1d73 1d87 1d9b 1daf 1dc3 1dd8 1dec 1e00 1e14 1e28 1e3d 1e51 1e65
    #|1e79 1e8d 1ea2 1eb6 1eca 1ede 1ef2 1f07 1f1b 1f2f 1f43 1f57 1f6c 1f80 1f94 1fa8
    #|1fbc 1fd1 1fe5 1ff9 200d 2021 2035 204a 205e 2072 2086 209a 20ae 20c3 20d7 20eb
    #|20ff 2113 2127 213c 2150 2164 2178 218c 21a0 21b5 21c9 21dd 21f1 2205 2219 222e
    #|2242 2256 226a 227e 2292 22a6 22bb 22cf 22e3 22f7 230b 231f 2333 2348 235c 2370
    #|2384 2398 23ac 23c0 23d5 23e9 23fd 2411 2425 2439 244d 2461 2476 248a 249e 24b2
    #|24c6 24da 24ee 2502 2517 252b 253f 2553 2567 257b 258f 25a3 25b7 25cb 25e0 25f4
    #|2608 261c 2630 2644 2658 266c 2680 2694 26a9 26bd 26d1 26e5 26f9 270d 2721 2735
    #|2749 275d 2771 2785 279a 27ae 27c2 27d6 27ea 27fe 2812 2826 283a 284e 2862 2876
    #|288a 289e 28b3 28c7 28db 28ef 2903 2917 292b 293f 2953 2967 297b 298f 29a3 29b7
    #|29cb 29df 29f3 2a07 2a1b 2a2f 2a43 2a58 2a6c 2a80 2a94 2aa8 2abc 2ad0 2ae4 2af8
    #|2b0c 2b20 2b34 2b48 2b5c 2b70 2b84 2b98 2bac 2bc0 2bd4 2be8 2bfc 2c10 2c24 2c38
    #|2c4c 2c60 2c74 2c88 2c9c 2cb0 2cc4 2cd8 2cec 2d00 2d14 2d28 2d3c 2d50 2d64 2d78
    #|2d8c 2da0 2db4 2dc8 2ddc 2df0 2e04 2e18 2e2c 2e40 2e54 2e68 2e7c 2e90 2ea3 2eb7
    #|2ecb 2edf 2ef3 2f07 2f1b 2f2f 2f43 2f57 2f6b 2f7f 2f93 2fa7 2fbb 2fcf 2fe3 2ff7
    #|300b 301e 3032 3046 305a 306e 3082 3096 30aa 30be 30d2 30e6 30fa 310e 3122 3135
    #|3149 315d 3171 3185 3199 31ad 31c1 31d5 31e9 31fd 3210 3224 3238 324c 3260 3274
    #|3288 329c 32b0 32c3 32d7 32eb 32ff 3313 3327 333b 334f 3363 3376 338a 339e 33b2
    #|33c6 33da 33ee 3401 3415 3429 343d 3451 3465 3479 348c 34a0 34b4 34c8 34dc 34f0
    #|3504 3517 352b 353f 3553 3567 357b 358e 35a2 35b6 35ca 35de 35f2 3605 3619 362d
    #|3641 3655 3668 367c 3690 36a4 36b8 36cb 36df 36f3 3707 371b 372f 3742 3756 376a
    #|377e 3791 37a5 37b9 37cd 37e1 37f4 3808 381c 3830 3844 3857 386b 387f 3893 38a6
    #|38ba 38ce 38e2 38f5 3909 391d 3931 3944 3958 396c 3980 3993 39a7 39bb 39cf 39e2
    #|39f6 3a0a 3a1e 3a31 3a45 3a59 3a6d 3a80 3a94 3aa8 3abb 3acf 3ae3 3af7 3b0a 3b1e
    #|3b32 3b45 3b59 3b6d 3b81 3b94 3ba8 3bbc 3bcf 3be3 3bf7 3c0b 3c1e 3c32 3c46 3c59
    #|3c6d 3c81 3c94 3ca8 3cbc 3ccf 3ce3 3cf7 3d0a 3d1e 3d32 3d45 3d59 3d6d 3d80 3d94
    #|3da8 3dbb 3dcf 3de3 3df6 3e0a 3e1e 3e31 3e45 3e59 3e6c 3e80 3e93 3ea7 3ebb 3ece
    #|3ee2 3ef6 3f09 3f1d 3f30 3f44 3f58 3f6b 3f7f 3f93 3fa6 3fba 3fcd 3fe1 3ff5 4008
    #|401c 402f 4043 4057 406a 407e 4091 40a5 40b8 40cc 40e0 40f3 4107 411a 412e 4142
    #|4155 4169 417c 4190 41a3 41b7 41ca 41de 41f2 4205 4219 422c 4240 4253 4267 427a
    #|428e 42a1 42b5 42c9 42dc 42f0 4303 4317 432a 433e 4351 4365 4378 438c 439f 43b3
    #|43c6 43da 43ed 4401 4414 4428 443b 444f 4462 4476 4489 449d 44b0 44c4 44d7 44eb
    #|44fe 4512 4525 4539 454c 4560 4573 4586 459a 45ad 45c1 45d4 45e8 45fb 460f 4622
    #|4636 4649 465c 4670 4683 4697 46aa 46be 46d1 46e5 46f8 470b 471f 4732 4746 4759
    #|476c 4780 4793 47a7 47ba 47cd 47e1 47f4 4808 481b 482e 4842 4855 4869 487c 488f
    #|48a3 48b6 48ca 48dd 48f0 4904 4917 492a 493e 4951 4965 4978 498b 499f 49b2 49c5
    #|49d9 49ec 49ff 4a13 4a26 4a39 4a4d 4a60 4a73 4a87 4a9a 4aad 4ac1 4ad4 4ae7 4afb
    #|4b0e 4b21 4b35 4b48 4b5b 4b6f 4b82 4b95 4ba8 4bbc 4bcf 4be2 4bf6 4c09 4c1c 4c2f
    #|4c43 4c56 4c69 4c7d 4c90 4ca3 4cb6 4cca 4cdd 4cf0 4d03 4d17 4d2a 4d3d 4d50 4d64
    #|4d77 4d8a 4d9d 4db1 4dc4 4dd7 4dea 4dfe 4e11 4e24 4e37 4e4b 4e5e 4e71 4e84 4e97
    #|4eab 4ebe 4ed1 4ee4 4ef7 4f0b 4f1e 4f31 4f44 4f57 4f6b 4f7e 4f91 4fa4 4fb7 4fcb
    #|4fde 4ff1 5004 5017 502a 503e 5051 5064 5077 508a 509d 50b1 50c4 50d7 50ea 50fd
    #|5110 5123 5137 514a 515d 5170 5183 5196 51a9 51bc 51d0 51e3 51f6 5209 521c 522f
    #|5242 5255 5268 527c 528f 52a2 52b5 52c8 52db 52ee 5301 5314 5327 533a 534e 5361
    #|5374 5387 539a 53ad 53c0 53d3 53e6 53f9 540c 541f 5432 5445 5458 546b 547e 5491
    #|54a5 54b8 54cb 54de 54f1 5504 5517 552a 553d 5550 5563 5576 5589 559c 55af 55c2
    #|55d5 55e8 55fb 560e 5621 5634 5647 565a 566d 5680 5693 56a6 56b9 56cb 56de 56f1
    #|5704 5717 572a 573d 5750 5763 5776 5789 579c 57af 57c2 57d5 57e8 57fb 580e 5820
    #|5833 5846 5859 586c 587f 5892 58a5 58b8 58cb 58de 58f0 5903 5916 5929 593c 594f
    #|5962 5975 5988 599a 59ad 59c0 59d3 59e6 59f9 5a0c 5a1f 5a31 5a44 5a57 5a6a 5a7d
    #|5a90 5aa2 5ab5 5ac8 5adb 5aee 5b01 5b13 5b26 5b39 5b4c 5b5f 5b72 5b84 5b97 5baa
    #|5bbd 5bd0 5be2 5bf5 5c08 5c1b 5c2e 5c40 5c53 5c66 5c79 5c8c 5c9e 5cb1 5cc4 5cd7
    #|5ce9 5cfc 5d0f 5d22 5d34 5d47 5d5a 5d6d 5d7f 5d92 5da5 5db8 5dca 5ddd 5df0 5e03
    #|5e15 5e28 5e3b 5e4d 5e60 5e73 5e86 5e98 5eab 5ebe 5ed0 5ee3 5ef6 5f09 5f1b 5f2e
    #|5f41 5f53 5f66 5f79 5f8b 5f9e 5fb1 5fc3 5fd6 5fe9 5ffb 600e 6021 6033 6046 6059
    #|606b 607e 6091 60a3 60b6 60c8 60db 60ee 6100 6113 6126 6138 614b 615d 6170 6183
    #|6195 61a8 61ba 61cd 61e0 61f2 6205 6217 622a 623d 624f 6262 6274 6287 6299 62ac
    #|62bf 62d1 62e4 62f6 6309 631b 632e 6340 6353 6366 6378 638b 639d 63b0 63c2 63d5
    #|63e7 63fa 640c 641f 6431 6444 6456 6469 647b 648e 64a0 64b3 64c5 64d8 64ea 64fd
    #|650f 6522 6534 6547 6559 656c 657e 6591 65a3 65b5 65c8 65da 65ed 65ff 6612 6624
    #|6637 6649 665b 666e 6680 6693 66a5 66b8 66ca 66dc 66ef 6701 6714 6726 6738 674b
    #|675d 6770 6782 6794 67a7 67b9 67cc 67de 67f0 6803 6815 6827 683a 684c 685e 6871
    #|6883 6896 68a8 68ba 68cd 68df 68f1 6904 6916 6928 693b 694d 695f 6972 6984 6996
    #|69a8 69bb 69cd 69df 69f2 6a04 6a16 6a29 6a3b 6a4d 6a5f 6a72 6a84 6a96 6aa9 6abb
    #|6acd 6adf 6af2 6b04 6b16 6b28 6b3b 6b4d 6b5f 6b71 6b84 6b96 6ba8 6bba 6bcd 6bdf
    #|6bf1 6c03 6c15 6c28 6c3a 6c4c 6c5e 6c70 6c83 6c95 6ca7 6cb9 6ccb 6cde 6cf0 6d02
    #|6d14 6d26 6d39 6d4b 6d5d 6d6f 6d81 6d93 6da6 6db8 6dca 6ddc 6dee 6e00 6e12 6e25
    #|6e37 6e49 6e5b 6e6d 6e7f 6e91 6ea3 6eb6 6ec8 6eda 6eec 6efe 6f10 6f22 6f34 6f46
    #|6f58 6f6b 6f7d 6f8f 6fa1 6fb3 6fc5 6fd7 6fe9 6ffb 700d 701f 7031 7043 7055 7068
    #|707a 708c 709e 70b0 70c2 70d4 70e6 70f8 710a 711c 712e 7140 7152 7164 7176 7188
    #|719a 71ac 71be 71d0 71e2 71f4 7206 7218 722a 723c 724e 7260 7272 7284 7296 72a8
    #|72ba 72cc 72dd 72ef 7301 7313 7325 7337 7349 735b 736d 737f 7391 73a3 73b5 73c7
    #|73d8 73ea 73fc 740e 7420 7432 7444 7456 7468 747a 748b 749d 74af 74c1 74d3 74e5
    #|74f7 7509 751a 752c 753e 7550 7562 7574 7585 7597 75a9 75bb 75cd 75df 75f0 7602
    #|7614 7626 7638 764a 765b 766d 767f 7691 76a3 76b4 76c6 76d8 76ea 76fb 770d 771f
    #|7731 7743 7754 7766 7778 778a 779b 77ad 77bf 77d1 77e2 77f4 7806 7818 7829 783b
    #|784d 785e 7870 7882 7894 78a5 78b7 78c9 78da 78ec 78fe 7910 7921 7933 7945 7956
    #|7968 797a 798b 799d 79af 79c0 79d2 79e4 79f5 7a07 7a19 7a2a 7a3c 7a4e 7a5f 7a71
    #|7a82 7a94 7aa6 7ab7 7ac9 7adb 7aec 7afe 7b0f 7b21 7b33 7b44 7b56 7b67 7b79 7b8b
    #|7b9c 7bae 7bbf 7bd1 7be2 7bf4 7c06 7c17 7c29 7c3a 7c4c 7c5d 7c6f 7c81 7c92 7ca4
    #|7cb5 7cc7 7cd8 7cea 7cfb 7d0d 7d1e 7d30 7d41 7d53 7d64 7d76 7d87 7d99 7daa 7dbc
    #|7dcd 7ddf 7df0 7e02 7e13 7e25 7e36 7e48 7e59 7e6b 7e7c 7e8e 7e9f 7eb0 7ec2 7ed3
    #|7ee5 7ef6 7f08 7f19 7f2b 7f3c 7f4d 7f5f 7f70 7f82 7f93 7fa4 7fb6 7fc7 7fd9 7fea
    #|7ffb 800d 801e 8030 8041 8052 8064 8075 8086 8098 80a9 80bb 80cc 80dd 80ef 8100
    #|8111 8123 8134 8145 8157 8168 8179 818b 819c 81ad 81bf 81d0 81e1 81f3 8204 8215
    #|8226 8238 8249 825a 826c 827d 828e 829f 82b1 82c2 82d3 82e5 82f6 8307 8318 832a
    #|833b 834c 835d 836f 8380 8391 83a2 83b3 83c5 83d6 83e7 83f8 840a 841b 842c 843d
    #|844e 8460 8471 8482 8493 84a4 84b6 84c7 84d8 84e9 84fa 850b 851d 852e 853f 8550
    #|8561 8572 8584 8595 85a6 85b7 85c8 85d9 85ea 85fb 860d 861e 862f 8640 8651 8662
    #|8673 8684 8695 86a7 86b8 86c9 86da 86eb 86fc 870d 871e 872f 8740 8751 8762 8773
    #|8784 8796 87a7 87b8 87c9 87da 87eb 87fc 880d 881e 882f 8840 8851 8862 8873 8884
    #|8895 88a6 88b7 88c8 88d9 88ea 88fb 890c 891d 892e 893f 8950 8961 8972 8983 8994
    #|89a5 89b6 89c6 89d7 89e8 89f9 8a0a 8a1b 8a2c 8a3d 8a4e 8a5f 8a70 8a81 8a92 8aa3
    #|8ab3 8ac4 8ad5 8ae6 8af7 8b08 8b19 8b2a 8b3b 8b4b 8b5c 8b6d 8b7e 8b8f 8ba0 8bb1
    #|8bc1 8bd2 8be3 8bf4 8c05 8c16 8c27 8c37 8c48 8c59 8c6a 8c7b 8c8c 8c9c 8cad 8cbe
    #|8ccf 8ce0 8cf0 8d01 8d12 8d23 8d34 8d44 8d55 8d66 8d77 8d87 8d98 8da9 8dba 8dca
    #|8ddb 8dec 8dfd 8e0d 8e1e 8e2f 8e40 8e50 8e61 8e72 8e83 8e93 8ea4 8eb5 8ec5 8ed6
    #|8ee7 8ef8 8f08 8f19 8f2a 8f3a 8f4b 8f5c 8f6c 8f7d 8f8e 8f9e 8faf 8fc0 8fd0 8fe1
    #|8ff2 9002 9013 9024 9034 9045 9056 9066 9077 9088 9098 90a9 90b9 90ca 90db 90eb
    #|90fc 910c 911d 912e 913e 914f 915f 9170 9181 9191 91a2 91b2 91c3 91d3 91e4 91f5
    #|9205 9216 9226 9237 9247 9258 9268 9279 9289 929a 92aa 92bb 92cc 92dc 92ed 92fd
    #|930e 931e 932f 933f 9350 9360 9370 9381 9391 93a2 93b2 93c3 93d3 93e4 93f4 9405
    #|9415 9426 9436 9447 9457 9467 9478 9488 9499 94a9 94ba 94ca 94da 94eb 94fb 950c
    #|951c 952c 953d 954d 955e 956e 957e 958f 959f 95af 95c0 95d0 95e1 95f1 9601 9612
    #|9622 9632 9643 9653 9663 9674 9684 9694 96a5 96b5 96c5 96d6 96e6 96f6 9707 9717
    #|9727 9738 9748 9758 9768 9779 9789 9799 97aa 97ba 97ca 97da 97eb 97fb 980b 981b
    #|982c 983c 984c 985c 986d 987d 988d 989d 98ad 98be 98ce 98de 98ee 98ff 990f 991f
    #|992f 993f 9950 9960 9970 9980 9990 99a0 99b1 99c1 99d1 99e1 99f1 9a01 9a12 9a22
    #|9a32 9a42 9a52 9a62 9a72 9a83 9a93 9aa3 9ab3 9ac3 9ad3 9ae3 9af3 9b04 9b14 9b24
    #|9b34 9b44 9b54 9b64 9b74 9b84 9b94 9ba4 9bb5 9bc5 9bd5 9be5 9bf5 9c05 9c15 9c25
    #|9c35 9c45 9c55 9c65 9c75 9c85 9c95 9ca5 9cb5 9cc5 9cd5 9ce5 9cf5 9d05 9d15 9d25
    #|9d35 9d45 9d55 9d65 9d75 9d85 9d95 9da5 9db5 9dc5 9dd5 9de5 9df5 9e05 9e15 9e25
    #|9e35 9e45 9e55 9e65 9e74 9e84 9e94 9ea4 9eb4 9ec4 9ed4 9ee4 9ef4 9f04 9f14 9f23
    #|9f33 9f43 9f53 9f63 9f73 9f83 9f93 9fa3 9fb2 9fc2 9fd2 9fe2 9ff2 a002 a012 a021
    #|a031 a041 a051 a061 a071 a080 a090 a0a0 a0b0 a0c0 a0cf a0df a0ef a0ff a10f a11e
    #|a12e a13e a14e a15e a16d a17d a18d a19d a1ac a1bc a1cc a1dc a1eb a1fb a20b a21b
    #|a22a a23a a24a a25a a269 a279 a289 a298 a2a8 a2b8 a2c8 a2d7 a2e7 a2f7 a306 a316
    #|a326 a335 a345 a355 a364 a374 a384 a393 a3a3 a3b3 a3c2 a3d2 a3e2 a3f1 a401 a411
    #|a420 a430 a440 a44f a45f a46e a47e a48e a49d a4ad a4bc a4cc a4dc a4eb a4fb a50a
    #|a51a a52a a539 a549 a558 a568 a577 a587 a597 a5a6 a5b6 a5c5 a5d5 a5e4 a5f4 a603
    #|a613 a622 a632 a641 a651 a660 a670 a67f a68f a69e a6ae a6bd a6cd a6dc a6ec a6fb
    #|a70b a71a a72a a739 a749 a758 a768 a777 a787 a796 a7a5 a7b5 a7c4 a7d4 a7e3 a7f3
    #|a802 a812 a821 a830 a840 a84f a85f a86e a87d a88d a89c a8ac a8bb a8ca a8da a8e9
    #|a8f8 a908 a917 a927 a936 a945 a955 a964 a973 a983 a992 a9a1 a9b1 a9c0 a9cf a9df
    #|a9ee a9fd aa0d aa1c aa2b aa3b aa4a aa59 aa69 aa78 aa87 aa96 aaa6 aab5 aac4 aad4
    #|aae3 aaf2 ab01 ab11 ab20 ab2f ab3e ab4e ab5d ab6c ab7b ab8b ab9a aba9 abb8 abc7
    #|abd7 abe6 abf5 ac04 ac14 ac23 ac32 ac41 ac50 ac60 ac6f ac7e ac8d ac9c acab acbb
    #|acca acd9 ace8 acf7 ad06 ad16 ad25 ad34 ad43 ad52 ad61 ad70 ad80 ad8f ad9e adad
    #|adbc adcb adda ade9 adf8 ae08 ae17 ae26 ae35 ae44 ae53 ae62 ae71 ae80 ae8f ae9e
    #|aead aebd aecc aedb aeea aef9 af08 af17 af26 af35 af44 af53 af62 af71 af80 af8f
    #|af9e afad afbc afcb afda afe9 aff8 b007 b016 b025 b034 b043 b052 b061 b070 b07f
    #|b08e b09d b0ac b0bb b0ca b0d9 b0e8 b0f6 b105 b114 b123 b132 b141 b150 b15f b16e
    #|b17d b18c b19b b1aa b1b8 b1c7 b1d6 b1e5 b1f4 b203 b212 b221 b22f b23e b24d b25c
    #|b26b b27a b289 b297 b2a6 b2b5 b2c4 b2d3 b2e2 b2f1 b2ff b30e b31d b32c b33b b349
    #|b358 b367 b376 b385 b393 b3a2 b3b1 b3c0 b3cf b3dd b3ec b3fb b40a b418 b427 b436
    #|b445 b453 b462 b471 b480 b48e b49d b4ac b4bb b4c9 b4d8 b4e7 b4f6 b504 b513 b522
    #|b530 b53f b54e b55c b56b b57a b588 b597 b5a6 b5b5 b5c3 b5d2 b5e1 b5ef b5fe b60d
    #|b61b b62a b638 b647 b656 b664 b673 b682 b690 b69f b6ae b6bc b6cb b6d9 b6e8 b6f7
    #|b705 b714 b722 b731 b740 b74e b75d b76b b77a b788 b797 b7a6 b7b4 b7c3 b7d1 b7e0
    #|b7ee b7fd b80b b81a b829 b837 b846 b854 b863 b871 b880 b88e b89d b8ab b8ba b8c8
    #|b8d7 b8e5 b8f4 b902 b911 b91f b92e b93c b94b b959 b968 b976 b984 b993 b9a1 b9b0
    #|b9be b9cd b9db b9ea b9f8 ba06 ba15 ba23 ba32 ba40 ba4f ba5d ba6b ba7a ba88 ba97
    #|baa5 bab3 bac2 bad0 bade baed bafb bb0a bb18 bb26 bb35 bb43 bb51 bb60 bb6e bb7c
    #|bb8b bb99 bba8 bbb6 bbc4 bbd3 bbe1 bbef bbfd bc0c bc1a bc28 bc37 bc45 bc53 bc62
    #|bc70 bc7e bc8c bc9b bca9 bcb7 bcc6 bcd4 bce2 bcf0 bcff bd0d bd1b bd29 bd38 bd46
    #|bd54 bd62 bd71 bd7f bd8d bd9b bdaa bdb8 bdc6 bdd4 bde2 bdf1 bdff be0d be1b be29
    #|be38 be46 be54 be62 be70 be7f be8d be9b bea9 beb7 bec5 bed4 bee2 bef0 befe bf0c
    #|bf1a bf28 bf37 bf45 bf53 bf61 bf6f bf7d bf8b bf99 bfa7 bfb6 bfc4 bfd2 bfe0 bfee
    #|bffc c00a c018 c026 c034 c042 c051 c05f c06d c07b c089 c097 c0a5 c0b3 c0c1 c0cf
    #|c0dd c0eb c0f9 c107 c115 c123 c131 c13f c14d c15b c169 c177 c185 c193 c1a1 c1af
    #|c1bd c1cb c1d9 c1e7 c1f5 c203 c211 c21f c22d c23b c249 c257 c265 c273 c281 c28f
    #|c29d c2ab c2b8 c2c6 c2d4 c2e2 c2f0 c2fe c30c c31a c328 c336 c344 c352 c35f c36d
    #|c37b c389 c397 c3a5 c3b3 c3c1 c3ce c3dc c3ea c3f8 c406 c414 c422 c42f c43d c44b
    #|c459 c467 c475 c482 c490 c49e c4ac c4ba c4c7 c4d5 c4e3 c4f1 c4ff c50d c51a c528
    #|c536 c544 c551 c55f c56d c57b c589 c596 c5a4 c5b2 c5c0 c5cd c5db c5e9 c5f7 c604
    #|c612 c620 c62d c63b c649 c657 c664 c672 c680 c68d c69b c6a9 c6b7 c6c4 c6d2 c6e0
    #|c6ed c6fb c709 c716 c724 c732 c73f c74d c75b c768 c776 c784 c791 c79f c7ad c7ba
    #|c7c8 c7d6 c7e3 c7f1 c7fe c80c c81a c827 c835 c842 c850 c85e c86b c879 c886 c894
    #|c8a2 c8af c8bd c8ca c8d8 c8e5 c8f3 c901 c90e c91c c929 c937 c944 c952 c95f c96d
    #|c97b c988 c996 c9a3 c9b1 c9be c9cc c9d9 c9e7 c9f4 ca02 ca0f ca1d ca2a ca38 ca45
    #|ca53 ca60 ca6e ca7b ca89 ca96 caa4 cab1 cabe cacc cad9 cae7 caf4 cb02 cb0f cb1d
    #|cb2a cb37 cb45 cb52 cb60 cb6d cb7b cb88 cb95 cba3 cbb0 cbbe cbcb cbd8 cbe6 cbf3
    #|cc01 cc0e cc1b cc29 cc36 cc43 cc51 cc5e cc6c cc79 cc86 cc94 cca1 ccae ccbc ccc9
    #|ccd6 cce4 ccf1 ccfe cd0c cd19 cd26 cd34 cd41 cd4e cd5b cd69 cd76 cd83 cd91 cd9e
    #|cdab cdb9 cdc6 cdd3 cde0 cdee cdfb ce08 ce15 ce23 ce30 ce3d ce4a ce58 ce65 ce72
    #|ce7f ce8d ce9a cea7 ceb4 cec2 cecf cedc cee9 cef6 cf04 cf11 cf1e cf2b cf38 cf46
    #|cf53 cf60 cf6d cf7a cf87 cf95 cfa2 cfaf cfbc cfc9 cfd6 cfe4 cff1 cffe d00b d018
    #|d025 d032 d040 d04d d05a d067 d074 d081 d08e d09b d0a9 d0b6 d0c3 d0d0 d0dd d0ea
    #|d0f7 d104 d111 d11e d12b d139 d146 d153 d160 d16d d17a d187 d194 d1a1 d1ae d1bb
    #|d1c8 d1d5 d1e2 d1ef d1fc d209 d216 d223 d230 d23d d24a d257 d264 d271 d27e d28b
    #|d298 d2a5 d2b2 d2bf d2cc d2d9 d2e6 d2f3 d300 d30d d31a d327 d334 d341 d34e d35b
    #|d368 d375 d382 d38f d39c d3a8 d3b5 d3c2 d3cf d3dc d3e9 d3f6 d403 d410 d41d d42a
    #|d436 d443 d450 d45d d46a d477 d484 d491 d49e d4aa d4b7 d4c4 d4d1 d4de d4eb d4f8
    #|d504 d511 d51e d52b d538 d545 d551 d55e d56b d578 d585 d591 d59e d5ab d5b8 d5c5
    #|d5d1 d5de d5eb d5f8 d605 d611 d61e d62b d638 d645 d651 d65e d66b d678 d684 d691
    #|d69e d6ab d6b7 d6c4 d6d1 d6de d6ea d6f7 d704 d710 d71d d72a d737 d743 d750 d75d
    #|d769 d776 d783 d78f d79c d7a9 d7b6 d7c2 d7cf d7dc d7e8 d7f5 d802 d80e d81b d828
    #|d834 d841 d84e d85a d867 d873 d880 d88d d899 d8a6 d8b3 d8bf d8cc d8d8 d8e5 d8f2
    #|d8fe d90b d917 d924 d931 d93d d94a d956 d963 d970 d97c d989 d995 d9a2 d9ae d9bb
    #|d9c8 d9d4 d9e1 d9ed d9fa da06 da13 da1f da2c da38 da45 da51 da5e da6a da77 da84
    #|da90 da9d daa9 dab6 dac2 dacf dadb dae7 daf4 db00 db0d db19 db26 db32 db3f db4b
    #|db58 db64 db71 db7d db8a db96 dba2 dbaf dbbb dbc8 dbd4 dbe1 dbed dbf9 dc06 dc12
    #|dc1f dc2b dc38 dc44 dc50 dc5d dc69 dc76 dc82 dc8e dc9b dca7 dcb3 dcc0 dccc dcd9
    #|dce5 dcf1 dcfe dd0a dd16 dd23 dd2f dd3b dd48 dd54 dd60 dd6d dd79 dd85 dd92 dd9e
    #|ddaa ddb7 ddc3 ddcf dddc dde8 ddf4 de01 de0d de19 de25 de32 de3e de4a de57 de63
    #|de6f de7b de88 de94 dea0 deac deb9 dec5 ded1 dedd deea def6 df02 df0e df1b df27
    #|df33 df3f df4c df58 df64 df70 df7c df89 df95 dfa1 dfad dfb9 dfc6 dfd2 dfde dfea
    #|dff6 e003 e00f e01b e027 e033 e03f e04c e058 e064 e070 e07c e088 e094 e0a1 e0ad
    #|e0b9 e0c5 e0d1 e0dd e0e9 e0f5 e102 e10e e11a e126 e132 e13e e14a e156 e162 e16e
    #|e17b e187 e193 e19f e1ab e1b7 e1c3 e1cf e1db e1e7 e1f3 e1ff e20b e217 e223 e22f
    #|e23c e248 e254 e260 e26c e278 e284 e290 e29c e2a8 e2b4 e2c0 e2cc e2d8 e2e4 e2f0
    #|e2fc e308 e314 e320 e32c e338 e344 e350 e35c e368 e374 e380 e38b e397 e3a3 e3af
    #|e3bb e3c7 e3d3 e3df e3eb e3f7 e403 e40f e41b e427 e433 e43f e44a e456 e462 e46e
    #|e47a e486 e492 e49e e4aa e4b6 e4c1 e4cd e4d9 e4e5 e4f1 e4fd e509 e515 e520 e52c
    #|e538 e544 e550 e55c e567 e573 e57f e58b e597 e5a3 e5af e5ba e5c6 e5d2 e5de e5ea
    #|e5f5 e601 e60d e619 e625 e630 e63c e648 e654 e660 e66b e677 e683 e68f e69a e6a6
    #|e6b2 e6be e6ca e6d5 e6e1 e6ed e6f9 e704 e710 e71c e727 e733 e73f e74b e756 e762
    #|e76e e77a e785 e791 e79d e7a8 e7b4 e7c0 e7cb e7d7 e7e3 e7ef e7fa e806 e812 e81d
    #|e829 e835 e840 e84c e858 e863 e86f e87b e886 e892 e89e e8a9 e8b5 e8c0 e8cc e8d8
    #|e8e3 e8ef e8fb e906 e912 e91d e929 e935 e940 e94c e958 e963 e96f e97a e986 e991
    #|e99d e9a9 e9b4 e9c0 e9cb e9d7 e9e3 e9ee e9fa ea05 ea11 ea1c ea28 ea33 ea3f ea4a
    #|ea56 ea62 ea6d ea79 ea84 ea90 ea9b eaa7 eab2 eabe eac9 ead5 eae0 eaec eaf7 eb03
    #|eb0e eb1a eb25 eb31 eb3c eb48 eb53 eb5f eb6a eb76 eb81 eb8d eb98 eba3 ebaf ebba
    #|ebc6 ebd1 ebdd ebe8 ebf4 ebff ec0a ec16 ec21 ec2d ec38 ec44 ec4f ec5a ec66 ec71
    #|ec7d ec88 ec93 ec9f ecaa ecb6 ecc1 eccc ecd8 ece3 ecef ecfa ed05 ed11 ed1c ed27
    #|ed33 ed3e ed4a ed55 ed60 ed6c ed77 ed82 ed8e ed99 eda4 edb0 edbb edc6 edd2 eddd
    #|ede8 edf4 edff ee0a ee15 ee21 ee2c ee37 ee43 ee4e ee59 ee65 ee70 ee7b ee86 ee92
    #|ee9d eea8 eeb3 eebf eeca eed5 eee1 eeec eef7 ef02 ef0e ef19 ef24 ef2f ef3a ef46
    #|ef51 ef5c ef67 ef73 ef7e ef89 ef94 ef9f efab efb6 efc1 efcc efd7 efe3 efee eff9
    #|f004 f00f f01b f026 f031 f03c f047 f052 f05e f069 f074 f07f f08a f095 f0a1 f0ac
    #|f0b7 f0c2 f0cd f0d8 f0e3 f0ef f0fa f105 f110 f11b f126 f131 f13c f147 f153 f15e
    #|f169 f174 f17f f18a f195 f1a0 f1ab f1b6 f1c2 f1cd f1d8 f1e3 f1ee f1f9 f204 f20f
    #|f21a f225 f230 f23b f246 f251 f25c f267 f272 f27d f288 f293 f29f f2aa f2b5 f2c0
    #|f2cb f2d6 f2e1 f2ec f2f7 f302 f30d f318 f323 f32e f339 f344 f34f f35a f364 f36f
    #|f37a f385 f390 f39b f3a6 f3b1 f3bc f3c7 f3d2 f3dd f3e8 f3f3 f3fe f409 f414 f41f
    #|f42a f435 f43f f44a f455 f460 f46b f476 f481 f48c f497 f4a2 f4ad f4b7 f4c2 f4cd
    #|f4d8 f4e3 f4ee f4f9 f504 f50f f519 f524 f52f f53a f545 f550 f55b f565 f570 f57b
    #|f586 f591 f59c f5a6 f5b1 f5bc f5c7 f5d2 f5dd f5e7 f5f2 f5fd f608 f613 f61d f628
    #|f633 f63e f649 f653 f65e f669 f674 f67f f689 f694 f69f f6aa f6b4 f6bf f6ca f6d5
    #|f6e0 f6ea f6f5 f700 f70b f715 f720 f72b f736 f740 f74b f756 f760 f76b f776 f781
    #|f78b f796 f7a1 f7ab f7b6 f7c1 f7cc f7d6 f7e1 f7ec f7f6 f801 f80c f816 f821 f82c
    #|f836 f841 f84c f856 f861 f86c f876 f881 f88c f896 f8a1 f8ac f8b6 f8c1 f8cc f8d6
    #|f8e1 f8ec f8f6 f901 f90b f916 f921 f92b f936 f941 f94b f956 f960 f96b f976 f980
    #|f98b f995 f9a0 f9aa f9b5 f9c0 f9ca f9d5 f9df f9ea f9f4 f9ff fa0a fa14 fa1f fa29
    #|fa34 fa3e fa49 fa53 fa5e fa69 fa73 fa7e fa88 fa93 fa9d faa8 fab2 fabd fac7 fad2
    #|fadc fae7 faf1 fafc fb06 fb11 fb1b fb26 fb30 fb3b fb45 fb50 fb5a fb65 fb6f fb7a
    #|fb84 fb8f fb99 fba4 fbae fbb8 fbc3 fbcd fbd8 fbe2 fbed fbf7 fc02 fc0c fc16 fc21
    #|fc2b fc36 fc40 fc4b fc55 fc5f fc6a fc74 fc7f fc89 fc93 fc9e fca8 fcb3 fcbd fcc7
    #|fcd2 fcdc fce7 fcf1 fcfb fd06 fd10 fd1a fd25 fd2f fd3a fd44 fd4e fd59 fd63 fd6d
    #|fd78 fd82 fd8c fd97 fda1 fdab fdb6 fdc0 fdca fdd5 fddf fde9 fdf4 fdfe fe08 fe13
    #|fe1d fe27 fe32 fe3c fe46 fe50 fe5b fe65 fe6f fe7a fe84 fe8e fe98 fea3 fead feb7
    #|fec1 fecc fed6 fee0 feeb fef5 feff ff09 ff14 ff1e ff28 ff32 ff3c ff47 ff51 ff5b
    #|ff65 ff70 ff7a ff84 ff8e ff98 ffa3 ffad ffb7 ffc1 ffcc ffd6 ffe0 ffea fff4 ffff
  // Each entry has four hexadecimal digits followed by a space or newline.
  ReadOnlyArray::makei(4096, index => {
    let offset = index * 5
    let mut value : UInt16 = 0
    for position in offset..<(offset + 4) {
      let digit = entries[position]
      let nibble = if digit <= '9' { digit - '0' } else { digit - 'a' + 10 }
      value = (value << 4) | nibble
    }
    value
  })
}

///|
/// Approximate atan2 in radians using the quantized arctangent table.
///
/// ```mbt check
/// test {
///   assert_eq(@geo.atan2_lookup(1.0, 1.0), 0.7853981633974483)
///   assert_eq(@geo.atan2_lookup(1.0, 2.0), 0.4635449082482628)
///   assert_eq(@geo.atan2_lookup(-2.0, -1.0), -2.0343412350431596)
///   assert_eq(@geo.atan2_lookup(-1.0, 0.0), -1.5707963267948966)
/// }
/// ```
pub fn atan2_lookup(y : Double, x : Double) -> Double {
  let half_pi = @math.PI * 0.5
  // The axis check uses the gap between 1.0 and the next Double.
  if x.abs() < 2.220446049250313e-16 {
    return if y >= 0.0 { half_pi } else { -half_pi }
  }

  let mut x = x
  let mut y = y
  let mut octant = 0
  if x < 0.0 {
    octant = 1
    x = -x
  }
  if y < 0.0 {
    octant = octant | 2
    y = -y
  }

  let mut ratio = y / x
  if ratio > 1.0 {
    octant = octant | 4
    ratio = 1.0 / ratio
  }
  // A NaN ratio has no table index.
  if ratio.is_nan() {
    return ratio
  }

  let angle = atan_table[(ratio * 4095.0).to_int()].to_double() / SCALING_FACTOR
  match octant {
    0 => angle
    1 => @math.PI - angle
    2 => -angle
    3 => -@math.PI + angle
    4 => half_pi - angle
    5 => half_pi + angle
    6 => -half_pi + angle
    _ => -half_pi - angle
  }
}
