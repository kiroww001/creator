CreatorConfig = CreatorConfig or {}
Config = CreatorConfig

Config.PlayerPed = {
    Animation = {
        PlayAnimation = true,
        dict = 'anim@amb@nightclub@peds@',
        anim = "rcmme_amanda1_stand_loop_cop",
    },
    ClothsSpawn = {
        male = {
            pants = 14,
            arms = 15,
            torse = 15,
            hands = 0,
            shoes = 34,
            accessories = 15,
            hair = 0
        },
        female = {
            pants = 15,
            arms = 15,
            torse = 15,
            hands = 0,
            shoes = 35,
            accessories = 15,
            hair = 0
        }
    }
}

Config.Utils = {
    Scaleforms = {
        UseScaleForm = true,
        ChangeCameraControls = { 188, 187 },
        scaleforms = {
            {
                controls = { 188, 187 },
                message = "Changer de caméra"
            },
            {
                controls = { 198, 225 },
                message = "Zoomer la caméra"
            },
            {
                controls = { 239, 225 },
                message = "Tourner le personnage"
            },
        }
    },
    Coords = vec4(-811.846130, 175.147247, 75.728882, 104.881889)
}

Config.SpawnCoords = vector4(-1041.988647, -2744.697510, 21.359411, 327.015320)
Config.Spawns = {
    LosSantos = vector4(-1041.988647, -2744.697510, 21.359411, 327.015320),
    SandyShores = vector4(1727.283325, 3288.899902, 41.163895, 254.953918),
    CayoPerico = vector4(4445.441406, -4476.757812, 4.328472, 193.881775)
}

Config.Barber = {
    OpenCommand = 'hairmenu',
    HelpNotification = 'Appuyez sur ~INPUT_CONTEXT~ pour accéder au salon de coiffure',
    Payment = {
        Enabled = true,
        Price = 500,
        PromptTitle = 'Paiement Coiffeur'
    },
    Blip = {
        enabled = true,
        sprite = 71,
        color = 0,
        scale = 0.6,
        shortRange = true,
        label = 'Salon de coiffure'
    },
    Marker = {
        type = 23,
        scale = vec3(0.3, 0.3, 0.3),
        color = { r = 255, g = 255, b = 255, a = 170 },
        distance = 12.0,
        interactDistance = 1.5,
    },
    Shops = {
        vec3(-814.3, -183.8, 36.6),
        vec3(136.8, -1708.4, 28.3),
        vec3(-1282.6, -1116.8, 6.0),
        vec3(1931.5, 3729.7, 31.8),
        vec3(1212.8, -472.9, 65.2),
        vec3(-32.9, -152.3, 56.1),
        vec3(-278.1, 6228.5, 30.7),
    }
}

Config.ClothingShop = {
    HelpNotification = 'Appuyez sur ~INPUT_CONTEXT~ pour accéder au magasin de vêtements',
    AccessoryHelpNotification = 'Appuyez sur ~INPUT_CONTEXT~ pour accéder au magasin d\'accessoires',
    Marker = {
        type = 23,
        scale = vec3(0.8, 0.8, 0.8),
        color = { r = 174, g = 174, b = 174, a = 170 },
        distance = 10.0,
        interactDistance = 1.5,
    },
    Blip = {
        enabled = true,
        sprite = 73,
        color = 47,
        scale = 0.6,
        shortRange = true,
        label = 'Magasin de vêtements'
    },
    AccessoryBlip = {
        enabled = false,
        sprite = 362,
        color = 0,
        scale = 0.6,
        shortRange = true,
        label = 'Magasin d\'accessoires'
    },
    Shops = {
vec3(72.59, -1399.08, 29.38),
        vec3(123.67, -219.55, 54.56),
        vec3(-1447.93, -242.63, 49.82),
        vec3(-704.00, -151.97, 37.42),
        vec3(-1193.66, -772.82, 17.32),
        vec3(-828.82, -1074.48, 11.33),
        vec3(-167.85, -299.02, 39.73),
        vec3(-3172.67, 1047.53, 20.86),
        vec3(-1107.80, 2708.45, 19.11),
        vec3(617.95, 2760.31, 42.09),
        vec3(1190.65, 2712.60, 38.22),
        vec3(1695.18, 4829.09, 42.06),
        vec3(10.66, 6514.99, 31.88),
        vec3(427.85, -800.22, 29.49),
    },
    AccessoryShops = {
        vec3(77.31, -1389.77, 29.41),
        vec3(-819.03, -1073.38, 11.33),
        vec3(-1191.83, -767.61, 17.32),
        vec3(-1456.59, -242.32, 49.81),
        vec3(-707.12, -160.53, 37.42),
        vec3(-160.57, -295.71, 39.73),
        vec3(124.85, -224.05, 54.55),
       vec3(424.12, -808.99, 29.49),
        vec3(-1101.17, 2710.63, 19.11),
        vec3(614.19, 2768.83, 42.09),
        vec3(1198.87, 2711.91, 38.22),
        vec3(1689.58, 4818.35, 42.06),
        vec3(4.25, 6512.81, 31.88),
    }
}

Config.TattooShop = {
    HelpNotification = 'Appuyez sur ~INPUT_CONTEXT~ pour accéder au salon de tatouage',
    UseLpCoreCreatorList = true,
    Payment = {
        Enabled = false,
        Price = 0,
        PromptTitle = 'Paiement Tatoueur'
    },
    Marker = {
        type = 23,
        scale = vec3(0.8, 0.8, 0.8),
        color = { r = 174, g = 174, b = 174, a = 170 },
        distance = 10.0,
        interactDistance = 1.5,
    },
    Blip = {
        enabled = true,
        sprite = 75,
        color = 1,
        scale = 0.6,
        shortRange = true,
        label = 'Salon de tatouage'
    },
    Shops = {
        vec3(1322.70, -1651.97, 52.28),
        vec3(322.08, 180.46, 103.59),
        vec3(-3171.53, 1075.64, 20.83),
        vec3(-1153.67, -1425.68, 4.95),
    }
}

Config.UI = {
    Fathers = {
        { name = "Benjamin", value = "benjamin" },
        { name = "Daniel",   value = "daniel" },
        { name = "Joshua",   value = "joshua" },
        { name = "Noah",     value = "noah" },
        { name = "Andrew",   value = "andrew" },
        { name = "Joan",     value = "joan" },
        { name = "Alex",     value = "alex" },
        { name = "Isaac",    value = "isaac" },
        { name = "Evan",     value = "evan" },
        { name = "Ethan",    value = "ethan" },
        { name = "Vincent",  value = "vincent" },
        { name = "Angel",    value = "angel" },
        { name = "Diego",    value = "diego" },
        { name = "Adrian",   value = "adrian" },
        { name = "Gabriel",  value = "gabriel" },
        { name = "Michael",  value = "michael" },
        { name = "Santiago", value = "santiago" },
        { name = "Kevin",    value = "kevin" },
        { name = "Louis",    value = "louis" },
        { name = "Samuel",   value = "samuel" },
        { name = "Anthony",  value = "anthony" },
        { name = "John",     value = "john" },
        { name = "Niko",     value = "niko" },
        { name = "Claude",   value = "claude" }
    },
    Mothers = {
        { name = "Hannah",    value = "hannah" },
        { name = "Audrey",    value = "audrey" },
        { name = "Jasmine",   value = "jasmine" },
        { name = "Giselle",   value = "giselle" },
        { name = "Amelia",    value = "amelia" },
        { name = "Isabella",  value = "isabella" },
        { name = "Zoe",       value = "zoe" },
        { name = "Ava",       value = "ava" },
        { name = "Camilla",   value = "camilla" },
        { name = "Violet",    value = "violet" },
        { name = "Sophia",    value = "sophia" },
        { name = "Eveline",   value = "eveline" },
        { name = "Nicole",    value = "nicole" },
        { name = "Ashley",    value = "ashley" },
        { name = "Grace",     value = "grace" },
        { name = "Brianna",   value = "brianna" },
        { name = "Natalie",   value = "natalie" },
        { name = "Olivia",    value = "olivia" },
        { name = "Elizabeth", value = "elizabeth" },
        { name = "Charlotte", value = "charlotte" },
        { name = "Emma",      value = "emma" },
        { name = "Misty",     value = "misty" }
    },
    Cloths = {
        male = {
            {
                name = "Homme 1",
                top = 10,
                pants = 10,
                shoes = 10
            },
            {
                name = "Homme 2",
                top = 11,
                pants = 11,
                shoes = 11
            },
            {
                name = "Homme 3",
                top = 12,
                pants = 12,
                shoes = 12
            },
            {
                name = "Homme 4",
                top = 13,
                pants = 13,
                shoes = 13
            }
        },
        female = {
            {
                name = "Femme 1",
                top = 10,
                pants = 10,
                shoes = 10
            },
            {
                name = "Femme 2",
                top = 11,
                pants = 11,
                shoes = 11
            },
            {
                name = "Femme 3",
                top = 12,
                pants = 12,
                shoes = 12
            },
            {
                name = "Femme 4",
                top = 13,
                pants = 13,
                shoes = 13
            }
        }
    }
}
