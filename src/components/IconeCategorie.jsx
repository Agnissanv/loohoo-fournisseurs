import React from 'react';
import {
  Baby, Car, Cog, Dumbbell, Footprints, Gem, Hammer, HeartPulse, House, Laptop, Leaf, Lightbulb, Package, Refrigerator, Scissors,
  Shirt, Smartphone, Sparkles, Sprout, Tag, Utensils, Wheat,
} from 'lucide-react';

const ICONES = {
  'Gadgets et nouveautés': Lightbulb,
  'Téléphonie et accessoires': Smartphone,
  'Électronique et informatique': Laptop,
  'Électroménager': Refrigerator,
  'Maison et cuisine': House,
  'Beauté et cosmétiques': Sparkles,
  'Santé et bien-être': HeartPulse,
  'Médecine traditionnelle': Leaf,
  'Mode et vêtements': Shirt,
  'Pagnes et tissus': Scissors,
  'Chaussures et sacs': Footprints,
  'Bijoux, montres et accessoires': Gem,
  'Bébé et enfants': Baby,
  'Sport et fitness': Dumbbell,
  'Alimentation et boissons': Utensils,
  'Agriculture et élevage': Wheat,
  'Quincaillerie et bâtiment': Hammer,
  'Auto, moto et véhicules': Car,
  'Machines et équipements professionnels': Cog,
  'Emballage, papeterie et fournitures': Package,
};

// Icône d'une catégorie (étiquette générique si la catégorie n'est pas dans la liste)
export default function IconeCategorie({ nom, size = 24 }) {
  const Icone = ICONES[nom] || (nom && /sprout|agri/i.test(nom) ? Sprout : Tag);
  return <Icone size={size} />;
}
